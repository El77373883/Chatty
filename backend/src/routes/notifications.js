
const express = require("express");
const db = require("../db");
const { requireAuth } = require("../middleware/auth");

const router = express.Router();

router.get("/", requireAuth, async (req, res) => {
  try {
    const result = await db.query(
      `SELECT n.id, n.type, n.is_read, n.created_at,
              n.post_id,
              u.username, u.display_name, u.avatar_url
       FROM notifications n
       LEFT JOIN users u ON u.id = n.actor_id
       WHERE n.recipient_id = $1
       ORDER BY n.created_at DESC
       LIMIT 100`,
      [req.user.id]
    );

    res.json({ notifications: result.rows });
  } catch (error) {
    console.error(error);
    res.status(500).json({ error: "No se pudieron cargar las notificaciones." });
  }
});

router.patch("/:id/read", requireAuth, async (req, res) => {
  try {
    const result = await db.query(
      `UPDATE notifications
       SET is_read = TRUE
       WHERE id = $1 AND recipient_id = $2
       RETURNING id`,
      [req.params.id, req.user.id]
    );

    if (!result.rowCount) {
      return res.status(404).json({ error: "Notificación no encontrada." });
    }

    res.json({ read: true });
  } catch (error) {
    console.error(error);
    res.status(500).json({ error: "No se pudo actualizar la notificación." });
  }
});

router.patch("/read-all", requireAuth, async (req, res) => {
  try {
    await db.query(
      "UPDATE notifications SET is_read = TRUE WHERE recipient_id = $1",
      [req.user.id]
    );

    res.json({ read: true });
  } catch (error) {
    console.error(error);
    res.status(500).json({ error: "No se pudieron actualizar las notificaciones." });
  }
});

module.exports = router;
