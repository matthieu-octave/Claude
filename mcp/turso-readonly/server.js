import { createClient } from "@libsql/client";
import { McpServer } from "@modelcontextprotocol/sdk/server/mcp.js";
import { StdioServerTransport } from "@modelcontextprotocol/sdk/server/stdio.js";
import { z } from "zod";

const MAX_ROWS = 1000;
const url = process.env.TURSO_DATABASE_URL;
if (!url) {
  console.error("TURSO_DATABASE_URL est requis");
  process.exit(1);
}

const db = createClient({
  url,
  // Facultatif : dans une session cloud, le proxy ajoute lui-même l'en-tête.
  authToken: process.env.TURSO_AUTH_TOKEN || undefined,
  intMode: "bigint",
});

// Refuse les écritures évidentes, et surtout COMMIT, qui validerait la transaction.
function assertReadStatement(sql) {
  const body = sql.replace(/^(?:\s+|--[^\n]*(?:\n|$)|\/\*[\s\S]*?\*\/)+/, "");
  if (!/^(select|with|values|explain)\b/i.test(body)) {
    throw new Error("Lecture seule : seuls SELECT, WITH, VALUES et EXPLAIN sont acceptés.");
  }
}

// Chaque requête a sa propre transaction, jamais validée : close() l'annule.
// Turso la reçoit en BEGIN TRANSACTION READONLY ; un fichier local ignore ce
// mode, d'où le contrôle de rowsAffected pour « WITH ... DELETE ».
async function readOnly(sql, args = []) {
  const tx = await db.transaction("read");
  try {
    const result = await tx.execute({ sql, args });
    if (result.rowsAffected > 0) throw new Error("Lecture seule : écriture annulée.");
    return result;
  } finally {
    tx.close();
  }
}

function toJson(value) {
  if (typeof value === "bigint") {
    const n = Number(value);
    return Number.isSafeInteger(n) ? n : value.toString();
  }
  if (value instanceof ArrayBuffer) return `<blob ${value.byteLength} octets>`;
  return value;
}

function format(result, limit = MAX_ROWS) {
  // Des tableaux plutôt que des objets : deux colonnes peuvent avoir le même nom.
  const rows = result.rows
    .slice(0, limit)
    .map((row) => result.columns.map((_, i) => toJson(row[i])));
  return {
    columns: result.columns,
    rows,
    rowCount: rows.length,
    truncated: result.rows.length > limit,
  };
}

const reply = (handler) => async (input) => {
  try {
    return { content: [{ type: "text", text: JSON.stringify(await handler(input), null, 2) }] };
  } catch (error) {
    return { isError: true, content: [{ type: "text", text: error.message }] };
  }
};

const server = new McpServer({ name: "turso-readonly", version: "1.0.0" });
const annotations = { readOnlyHint: true, destructiveHint: false };

server.registerTool(
  "list_tables",
  { description: "Liste les tables et les vues de la base.", inputSchema: {}, annotations },
  reply(async () =>
    format(
      await readOnly(
        "SELECT name, type FROM sqlite_schema WHERE type IN ('table', 'view') AND name NOT LIKE 'sqlite\\_%' ESCAPE '\\' ORDER BY name",
      ),
    ),
  ),
);

server.registerTool(
  "describe_table",
  {
    description: "Donne les colonnes et le SQL de création (index compris) d'une table ou d'une vue.",
    inputSchema: { table: z.string().min(1) },
    annotations,
  },
  reply(async ({ table }) => {
    const columns = await readOnly(
      'SELECT name, type, "notnull", dflt_value, pk FROM pragma_table_info(?)',
      [table],
    );
    if (columns.rows.length === 0) throw new Error(`Table introuvable : ${table}`);
    const schema = await readOnly(
      "SELECT sql FROM sqlite_schema WHERE tbl_name = ? COLLATE NOCASE AND sql IS NOT NULL",
      [table],
    );
    return { columns: format(columns), sql: schema.rows.map((row) => row.sql) };
  }),
);

server.registerTool(
  "query",
  {
    description:
      "Exécute une seule requête SQL de lecture. Utiliser ? et args pour les valeurs, et LIMIT sur les grandes tables.",
    inputSchema: {
      sql: z.string().min(1),
      args: z.array(z.union([z.string(), z.number(), z.boolean(), z.null()])).default([]),
      limit: z.number().int().min(1).max(MAX_ROWS).default(100),
    },
    annotations,
  },
  reply(async ({ sql, args, limit }) => {
    assertReadStatement(sql);
    return format(await readOnly(sql, args), limit);
  }),
);

await server.connect(new StdioServerTransport());
