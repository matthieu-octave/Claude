import assert from "node:assert/strict";
import { mkdtempSync, rmSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { after, before, test } from "node:test";
import { createClient } from "@libsql/client";
import { Client } from "@modelcontextprotocol/sdk/client/index.js";
import { StdioClientTransport } from "@modelcontextprotocol/sdk/client/stdio.js";

const dir = mkdtempSync(join(tmpdir(), "turso-mcp-"));
const url = `file:${join(dir, "test.db")}`;
const db = createClient({ url });
const client = new Client({ name: "test", version: "1.0.0" });

async function call(name, args = {}) {
  const result = await client.callTool({ name, arguments: args });
  const text = result.content[0].text;
  return result.isError ? { error: text } : JSON.parse(text);
}

before(async () => {
  await db.executeMultiple(`
    CREATE TABLE users (id INTEGER PRIMARY KEY, name TEXT NOT NULL);
    INSERT INTO users (name) VALUES ('Ada'), ('Linus'), ('Grace');
  `);
  await client.connect(
    new StdioClientTransport({
      command: process.execPath,
      args: [join(import.meta.dirname, "server.js")],
      env: { ...process.env, TURSO_DATABASE_URL: url },
    }),
  );
});

after(async () => {
  await client.close();
  db.close();
  rmSync(dir, { recursive: true, force: true });
});

test("liste et décrit les tables", async () => {
  assert.deepEqual((await call("list_tables")).rows, [["users", "table"]]);
  const table = await call("describe_table", { table: "users" });
  assert.deepEqual(table.columns.rows.map((row) => row[0]), ["id", "name"]);
  assert.match(table.sql[0], /CREATE TABLE users/);
  assert.match((await call("describe_table", { table: "absente" })).error, /introuvable/);
});

test("lit avec des paramètres et signale la troncature", async () => {
  const one = await call("query", { sql: "SELECT name FROM users WHERE id = ?", args: [2] });
  assert.deepEqual(one.rows, [["Linus"]]);
  const cut = await call("query", { sql: "-- note\nSELECT * FROM users", limit: 2 });
  assert.equal(cut.rowCount, 2);
  assert.equal(cut.truncated, true);
});

test("conserve les grands entiers et les colonnes homonymes", async () => {
  const result = await call("query", { sql: "SELECT 9007199254740993 AS a, 1 AS a" });
  assert.deepEqual(result.rows, [["9007199254740993", 1]]);
});

test("aucune écriture n'est conservée", async () => {
  for (const sql of [
    "DELETE FROM users",
    "DROP TABLE users",
    "PRAGMA user_version = 5",
    "COMMIT",
    "SELECT 1; DELETE FROM users",
    "SELECT 1; COMMIT",
    "/* SELECT */ UPDATE users SET name = 'x'",
    // Passent le filtre : la transaction doit les annuler.
    "WITH x AS (SELECT 1) DELETE FROM users",
    "WITH x AS (SELECT 1) DELETE FROM users RETURNING id",
    "WITH x AS (SELECT 1) INSERT INTO users (name) SELECT 'x' FROM x",
  ]) {
    await call("query", { sql });
  }
  const { rows } = await db.execute("SELECT name FROM users ORDER BY id");
  assert.deepEqual(rows.map((row) => row.name), ["Ada", "Linus", "Grace"]);
});

test("signale le refus d'une écriture", async () => {
  for (const sql of ["DELETE FROM users", "COMMIT", "WITH x AS (SELECT 1) DELETE FROM users"]) {
    assert.match((await call("query", { sql })).error, /Lecture seule/, sql);
  }
});
