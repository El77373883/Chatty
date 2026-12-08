const express = require("express");
const db = require("../db");
const { requireAuth } = require("../middleware/auth");

const router = express.Router();

// GET /api/search?q=texto  (busca por nombre o @usuario)
router.get("/", requireAuth, async (req, res) => {
  try {
    const q = String(req.query.q || "")
      .trim()
      .replace(/^@/, "")
      .slice(0, 50)
      .replace(/[\\%_]/g, "\\$&");

    const result = await db.query(
      `SELECT id, username, display_name, avatar_url, lives_in, is_verified, is_admin,
              (CASE WHEN plaque_enabled THEN active_plaque END) AS plaque
       FROM users
       WHERE id <> $1
       AND (username ILIKE $2 OR display_name ILIKE $2)
       ORDER BY username
       LIMIT 30`,
      [req.user.id, `%${q}%`]
    );

    res.json({ users: result.rows });
  } catch (error) {
    console.error(error);
    res.status(500).json({ error: "No se pudo buscar." });
  }
});

module.exports = router;
