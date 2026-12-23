-- Suivi des clients, projets, devis et factures (Turso / libSQL).
--
-- Montants : entiers, en centimes d'euro HT (12,50 € = 1250).
-- TVA      : entier, en centièmes de pour cent (20 % = 2000 ; 5,5 % = 550).
-- Quantités : entiers, en centièmes (1 = 100 ; 1,5 = 150).
-- Dates    : texte ISO « AAAA-MM-JJ » ; horodatages en UTC.
--
-- Le script s'arrête sans rien créer si l'une des tables existe déjà.

PRAGMA foreign_keys = ON;

BEGIN;

CREATE TABLE clients (
  id          INTEGER PRIMARY KEY,
  nom         TEXT NOT NULL CHECK (trim(nom) <> ''),
  type        TEXT NOT NULL DEFAULT 'entreprise' CHECK (type IN ('entreprise', 'particulier', 'association')),
  statut      TEXT NOT NULL DEFAULT 'prospect' CHECK (statut IN ('prospect', 'actif', 'archive')),
  siret       TEXT UNIQUE CHECK (length(siret) = 14 AND siret NOT GLOB '*[^0-9]*'),
  numero_tva  TEXT,
  email       TEXT,
  telephone   TEXT,
  adresse     TEXT,
  code_postal TEXT,
  ville       TEXT,
  pays        TEXT NOT NULL DEFAULT 'FR' CHECK (length(pays) = 2),
  notes       TEXT,
  cree_le     TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP
) STRICT;

CREATE TABLE contacts (
  id        INTEGER PRIMARY KEY,
  client_id INTEGER NOT NULL REFERENCES clients (id) ON DELETE CASCADE,
  prenom    TEXT,
  nom       TEXT NOT NULL,
  fonction  TEXT,
  email     TEXT,
  telephone TEXT,
  principal INTEGER NOT NULL DEFAULT 0 CHECK (principal IN (0, 1)),
  cree_le   TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP
) STRICT;

CREATE TABLE projets (
  id             INTEGER PRIMARY KEY,
  client_id      INTEGER NOT NULL REFERENCES clients (id) ON DELETE RESTRICT,
  nom            TEXT NOT NULL,
  description    TEXT,
  statut         TEXT NOT NULL DEFAULT 'a_faire' CHECK (statut IN ('a_faire', 'en_cours', 'en_pause', 'termine', 'annule')),
  url            TEXT,
  budget_ht      INTEGER CHECK (budget_ht >= 0),
  date_debut     TEXT CHECK (date_debut IS date(date_debut)),
  date_fin       TEXT CHECK (date_fin IS date(date_fin)),
  cree_le        TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CHECK (date_fin >= date_debut),
  UNIQUE (id, client_id) -- cible des clés étrangères de devis et factures
) STRICT;

CREATE TABLE taches (
  id             INTEGER PRIMARY KEY,
  projet_id      INTEGER NOT NULL REFERENCES projets (id) ON DELETE CASCADE,
  titre          TEXT NOT NULL,
  description    TEXT,
  statut         TEXT NOT NULL DEFAULT 'a_faire' CHECK (statut IN ('a_faire', 'en_cours', 'terminee')),
  priorite       INTEGER NOT NULL DEFAULT 2 CHECK (priorite BETWEEN 1 AND 3), -- 1 = haute
  echeance       TEXT CHECK (echeance IS date(echeance)),
  minutes_passees INTEGER NOT NULL DEFAULT 0 CHECK (minutes_passees >= 0),
  cree_le        TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP
) STRICT;

CREATE TABLE devis (
  id            INTEGER PRIMARY KEY,
  numero        TEXT UNIQUE,
  client_id     INTEGER NOT NULL REFERENCES clients (id) ON DELETE RESTRICT,
  projet_id     INTEGER,
  objet         TEXT,
  statut        TEXT NOT NULL DEFAULT 'brouillon' CHECK (statut IN ('brouillon', 'envoye', 'accepte', 'refuse', 'expire')),
  date_emission TEXT CHECK (date_emission IS date(date_emission)),
  date_validite TEXT CHECK (date_validite IS date(date_validite)),
  notes         TEXT,
  cree_le       TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,
  -- Numéro et date deviennent obligatoires dès la sortie du brouillon.
  CHECK (statut = 'brouillon' OR (numero IS NOT NULL AND date_emission IS NOT NULL)),
  UNIQUE (id, client_id), -- cible de la clé étrangère de factures
  -- Le projet doit appartenir au même client.
  FOREIGN KEY (projet_id, client_id) REFERENCES projets (id, client_id) ON DELETE RESTRICT
) STRICT;

CREATE TABLE lignes_devis (
  id               INTEGER PRIMARY KEY,
  devis_id         INTEGER NOT NULL REFERENCES devis (id) ON DELETE CASCADE,
  position         INTEGER NOT NULL DEFAULT 1,
  designation      TEXT NOT NULL,
  quantite         INTEGER NOT NULL DEFAULT 100 CHECK (quantite > 0),
  prix_unitaire_ht INTEGER NOT NULL, -- négatif pour une remise
  taux_tva         INTEGER NOT NULL DEFAULT 2000 CHECK (taux_tva BETWEEN 0 AND 10000)
) STRICT;

CREATE TABLE factures (
  id            INTEGER PRIMARY KEY,
  numero        TEXT UNIQUE,
  client_id     INTEGER NOT NULL REFERENCES clients (id) ON DELETE RESTRICT,
  projet_id     INTEGER,
  devis_id      INTEGER,
  objet         TEXT,
  -- « Payée » et « en retard » se déduisent des paiements : voir vue_factures.
  statut        TEXT NOT NULL DEFAULT 'brouillon' CHECK (statut IN ('brouillon', 'emise', 'annulee')),
  date_emission TEXT CHECK (date_emission IS date(date_emission)),
  date_echeance TEXT CHECK (date_echeance IS date(date_echeance)),
  notes         TEXT,
  cree_le       TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CHECK (statut = 'brouillon' OR (numero IS NOT NULL AND date_emission IS NOT NULL AND date_echeance IS NOT NULL)),
  -- Le projet et le devis doivent appartenir au même client.
  FOREIGN KEY (projet_id, client_id) REFERENCES projets (id, client_id) ON DELETE RESTRICT,
  FOREIGN KEY (devis_id, client_id) REFERENCES devis (id, client_id) ON DELETE RESTRICT
) STRICT;

CREATE TABLE lignes_facture (
  id               INTEGER PRIMARY KEY,
  facture_id       INTEGER NOT NULL REFERENCES factures (id) ON DELETE CASCADE,
  position         INTEGER NOT NULL DEFAULT 1,
  designation      TEXT NOT NULL,
  quantite         INTEGER NOT NULL DEFAULT 100 CHECK (quantite > 0),
  prix_unitaire_ht INTEGER NOT NULL, -- négatif pour une remise
  taux_tva         INTEGER NOT NULL DEFAULT 2000 CHECK (taux_tva BETWEEN 0 AND 10000)
) STRICT;

CREATE TABLE paiements (
  id            INTEGER PRIMARY KEY,
  facture_id    INTEGER NOT NULL REFERENCES factures (id) ON DELETE RESTRICT,
  montant       INTEGER NOT NULL CHECK (montant <> 0), -- TTC ; négatif pour un remboursement
  date_paiement TEXT NOT NULL CHECK (date_paiement IS date(date_paiement)),
  moyen         TEXT NOT NULL DEFAULT 'virement' CHECK (moyen IN ('virement', 'carte', 'cheque', 'especes', 'prelevement', 'autre')),
  reference     TEXT,
  cree_le       TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP
) STRICT;

CREATE INDEX idx_contacts_client ON contacts (client_id);
CREATE UNIQUE INDEX idx_contacts_principal ON contacts (client_id) WHERE principal = 1;
CREATE INDEX idx_projets_client ON projets (client_id);
CREATE INDEX idx_taches_projet ON taches (projet_id, statut);
CREATE INDEX idx_devis_client ON devis (client_id);
CREATE INDEX idx_devis_projet ON devis (projet_id);
CREATE INDEX idx_lignes_devis_devis ON lignes_devis (devis_id, position);
CREATE INDEX idx_factures_client ON factures (client_id);
CREATE INDEX idx_factures_projet ON factures (projet_id);
CREATE INDEX idx_factures_devis ON factures (devis_id);
CREATE INDEX idx_lignes_facture_facture ON lignes_facture (facture_id, position);
CREATE INDEX idx_paiements_facture ON paiements (facture_id);

-- Totaux en centimes. La TVA est arrondie une fois par taux, pas par ligne.
CREATE VIEW vue_devis AS
WITH par_taux AS (
  SELECT devis_id, taux_tva, SUM(CAST(ROUND(quantite * prix_unitaire_ht / 100.0) AS INTEGER)) AS ht
  FROM lignes_devis GROUP BY devis_id, taux_tva
), totaux AS (
  SELECT devis_id, SUM(ht) AS ht, SUM(CAST(ROUND(ht * taux_tva / 10000.0) AS INTEGER)) AS tva
  FROM par_taux GROUP BY devis_id
)
SELECT d.id, d.numero, c.nom AS client, d.objet, d.statut, d.date_emission, d.date_validite,
       COALESCE(t.ht, 0) AS total_ht,
       COALESCE(t.tva, 0) AS total_tva,
       COALESCE(t.ht + t.tva, 0) AS total_ttc
FROM devis d
JOIN clients c ON c.id = d.client_id
LEFT JOIN totaux t ON t.devis_id = d.id;

CREATE VIEW vue_factures AS
WITH par_taux AS (
  SELECT facture_id, taux_tva, SUM(CAST(ROUND(quantite * prix_unitaire_ht / 100.0) AS INTEGER)) AS ht
  FROM lignes_facture GROUP BY facture_id, taux_tva
), totaux AS (
  SELECT facture_id, SUM(ht) AS ht, SUM(CAST(ROUND(ht * taux_tva / 10000.0) AS INTEGER)) AS tva
  FROM par_taux GROUP BY facture_id
), regles AS (
  SELECT facture_id, SUM(montant) AS paye FROM paiements GROUP BY facture_id
), base AS (
  SELECT f.id, f.numero, c.nom AS client, f.objet, f.statut, f.date_emission, f.date_echeance,
         COALESCE(t.ht, 0) AS total_ht,
         COALESCE(t.tva, 0) AS total_tva,
         COALESCE(t.ht + t.tva, 0) AS total_ttc,
         COALESCE(r.paye, 0) AS total_paye
  FROM factures f
  JOIN clients c ON c.id = f.client_id
  LEFT JOIN totaux t ON t.facture_id = f.id
  LEFT JOIN regles r ON r.facture_id = f.id
)
SELECT *,
       CASE WHEN statut = 'emise' THEN total_ttc - total_paye ELSE 0 END AS reste_a_payer,
       CASE
         WHEN statut <> 'emise' THEN statut
         WHEN total_paye >= total_ttc THEN 'payee'
         WHEN date_echeance < date('now') THEN 'en_retard'
         WHEN total_paye > 0 THEN 'partiellement_payee'
         ELSE 'a_payer'
       END AS etat
FROM base;

COMMIT;
