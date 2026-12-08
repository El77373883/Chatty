const express = require("express");
const db = require("../db");
const { requireAuth } = require("../middleware/auth");

const router = express.Router();

// Editar mi perfil: PATCH /api/profile
router.patch("/", requireAuth, async (req, res) => {
  try {
    const { display_name, bio, avatar_url } = req.body;
    const nombre = typeof display_name === "string" ? display_name.trim() : "";

    if (!nombre || nombre.length > 60 || typeof bio !== "string" || bio.length > 160) {
      return res.status(400).json({ error: "Revisa el nombre y la biografía." });
    }
    if (avatar_url != null && !/^\/uploads\/[\w-]+\.(jpg|jpeg|png|gif)$/.test(avatar_url)) {
      return res.status(400).json({ error: "Foto no válida." });
    }

    await db.query(
      `UPDATE users
       SET display_name = $1, bio = $2, avatar_url = COALESCE($3, avatar_url)
       WHERE id = $4`,
      [nombre, bio.trim(), avatar_url ?? null, req.user.id]
    );

    res.json({ saved: true });
  } catch (error) {
    console.error(error);
    res.status(500).json({ error: "No se pudo guardar el perfil." });
  }
});

module.exports = router;
