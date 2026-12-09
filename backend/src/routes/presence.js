const express = require("express");
const db = require("../db");
const { requireAuth } = require("../middleware/auth");

const router = express.Router();

const ESTADOS = ["disponible", "ocupado", "ausente", "personalizado"];

// POST /api/presence/ping  (la app lo manda cada ~45 s mientras está abierta)
router.post("/ping", requireAuth, async (req, res) => {
  try {
    await db.query("UPDATE users SET last_seen_at = NOW() WHERE id = $1", [req.user.id]);
    res.json({ ok: true });
  } catch (error) {
    console.error(error);
    res.status(500).json({ error: "No se pudo actualizar." });
  }
});

// GET /api/presence/me
router.get("/me", requireAuth, async (req, res) => {
  try {
    const r = await db.query(
      "SELECT presence_status, status_text FROM users WHERE id = $1",
      [req.user.id]
    );
    res.json({
      status: (r.rows[0] && r.rows[0].presence_status) || "disponible",
      text: (r.rows[0] && r.rows[0].status_text) || ""
    });
  } catch (error) {
    console.error(error);
    res.status(500).json({ error: "No se pudo cargar tu estado." });
  }
});

// PATCH /api/presence/status  { status, text }
router.patch("/status", requireAuth, async (req, res) => {
  try {
    const { status, text } = req.body || {};
    if (!ESTADOS.includes(status)) {
      return res.status(400).json({ error: "Estado no válido." });
    }

    let texto = null;
    if (status === "personalizado") {
      texto = typeof text === "string" ? text.trim() : "";
      if (!texto || texto.length > 40) {
        return res.status(400).json({ error: "Escribe tu estado (máx. 40 caracteres)." });
      }
    }

    await db.query(
      "UPDATE users SET presence_status = $1, status_text = $2, last_seen_at = NOW() WHERE id = $3",
      [status, texto, req.user.id]
    );
    res.json({ saved: true });
  } catch (error) {
    console.error(error);
    res.status(500).json({ error: "No se pudo guardar tu estado." });
  }
});

module.exports = router;
