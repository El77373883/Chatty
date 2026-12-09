const express = require("express");
const db = require("../db");
const { requireAuth } = require("../middleware/auth");

const router = express.Router();

// Placas de nombre disponibles (el dibujo de cada una vive en la app)
const CATALOGO = [
  // Animadas (gratis por ahora para probar; después se les pone precio)
  { id: "llamas", name: "Llamas", price: 0 },
  { id: "llamas_azules", name: "Llamas azules", price: 0 },
  { id: "rayos", name: "Rayos", price: 0 },
  { id: "nieve", name: "Nevada", price: 0 },
  { id: "matrix_lluvia", name: "Lluvia Matrix", price: 0 },
  { id: "aurora_boreal", name: "Aurora boreal", price: 0 },
  { id: "estrellas", name: "Estrellas", price: 0 },
  { id: "ondas", name: "Ondas", price: 0 },
  { id: "petalos", name: "Pétalos", price: 0 },
  // Estáticas
  { id: "aurora", name: "Aurora", price: 0 },
  { id: "atardecer", name: "Atardecer", price: 300 },
  { id: "oceano", name: "Océano", price: 300 },
  { id: "sakura", name: "Sakura", price: 400 },
  { id: "neon", name: "Neón", price: 500 },
  { id: "fuego", name: "Fuego", price: 600 },
  { id: "hielo", name: "Hielo", price: 600 },
  { id: "galaxia", name: "Galaxia", price: 800 },
  { id: "matrix", name: "Matrix", price: 800 },
  { id: "oro", name: "Oro real", price: 1500 }
];

const porId = (id) => CATALOGO.find((p) => p.id === id);

async function estado(userId) {
  const u = await db.query(
    "SELECT coins, active_plaque, plaque_enabled FROM users WHERE id = $1",
    [userId]
  );
  const mias = await db.query(
    "SELECT plaque_id FROM user_plaques WHERE user_id = $1",
    [userId]
  );
  const owned = new Set(mias.rows.map((r) => r.plaque_id));
  CATALOGO.filter((p) => p.price === 0).forEach((p) => owned.add(p.id));

  return {
    coins: u.rows[0].coins,
    active: u.rows[0].active_plaque,
    enabled: u.rows[0].plaque_enabled,
    owned: [...owned],
    catalog: CATALOGO
  };
}

// GET /api/shop
router.get("/", requireAuth, async (req, res) => {
  try {
    res.json(await estado(req.user.id));
  } catch (error) {
    console.error(error);
    res.status(500).json({ error: "No se pudo abrir la tienda." });
  }
});

// POST /api/shop/buy   { id }
router.post("/buy", requireAuth, async (req, res) => {
  const placa = porId(req.body && req.body.id);
  if (!placa) return res.status(400).json({ error: "Placa no válida." });

  const client = await db.pool.connect();
  try {
    await client.query("BEGIN");

    const ya = await client.query(
      "SELECT 1 FROM user_plaques WHERE user_id = $1 AND plaque_id = $2",
      [req.user.id, placa.id]
    );
    if (ya.rowCount || placa.price === 0) {
      await client.query("ROLLBACK");
      return res.status(400).json({ error: "Ya tienes esta placa." });
    }

    const cobro = await client.query(
      `UPDATE users SET coins = coins - $1
       WHERE id = $2 AND coins >= $1
       RETURNING coins`,
      [placa.price, req.user.id]
    );
    if (!cobro.rowCount) {
      await client.query("ROLLBACK");
      return res.status(402).json({ error: "No te alcanzan las monedas." });
    }

    await client.query(
      "INSERT INTO user_plaques (user_id, plaque_id) VALUES ($1, $2)",
      [req.user.id, placa.id]
    );
    await client.query("COMMIT");
    res.status(201).json(await estado(req.user.id));
  } catch (error) {
    await client.query("ROLLBACK");
    console.error(error);
    res.status(500).json({ error: "No se pudo completar la compra." });
  } finally {
    client.release();
  }
});

// PATCH /api/shop/equip   { id?: "neon", enabled?: true|false }
router.patch("/equip", requireAuth, async (req, res) => {
  try {
    const { id, enabled } = req.body || {};
    const campos = [];
    const valores = [];

    if (id !== undefined) {
      const actual = await estado(req.user.id);
      if (!porId(id) || !actual.owned.includes(id)) {
        return res.status(403).json({ error: "Aún no tienes esa placa." });
      }
      valores.push(id);
      campos.push(`active_plaque = $${valores.length}`);
    }
    if (enabled !== undefined) {
      if (typeof enabled !== "boolean") {
        return res.status(400).json({ error: "Valor no válido." });
      }
      valores.push(enabled);
      campos.push(`plaque_enabled = $${valores.length}`);
    }
    if (!campos.length) {
      return res.status(400).json({ error: "No hay cambios." });
    }

    valores.push(req.user.id);
    await db.query(
      `UPDATE users SET ${campos.join(", ")} WHERE id = $${valores.length}`,
      valores
    );
    res.json(await estado(req.user.id));
  } catch (error) {
    console.error(error);
    res.status(500).json({ error: "No se pudo cambiar la placa." });
  }
});

module.exports = router;
