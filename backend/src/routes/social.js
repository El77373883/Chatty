
const express = require("express");
const db = require("../db");
const { requireAuth } = require("../middleware/auth");

const router = express.Router();

// ======================================
// SOLICITAR SEGUIR / SEGUIR CUENTA
// ======================================

router.post("/users/:id/follow", requireAuth, async (req, res) => {
  const target = req.params.id;
  const me = req.user.id;

  try {
    if (target === me) {
      return res.status(400).json({
        error: "No puedes seguirte a ti mismo."
      });
    }

    const user = await db.query(
      "SELECT id, is_private FROM users WHERE id = $1",
      [target]
    );

    if (!user.rowCount) {
      return res.status(404).json({
        error: "Usuario no encontrado."
      });
    }

    // Comprobar si ya lo sigue
    const existingFollow = await db.query(
      `SELECT id FROM follows
       WHERE follower_id = $1 AND following_id = $2`,
      [me, target]
    );

    if (existingFollow.rowCount) {
      return res.json({
        following: true,
        requested: false,
        message: "Ya sigues a este usuario."
      });
    }

    // Cuenta privada: crear solicitud
    if (user.rows[0].is_private) {
      const request = await db.query(
        `INSERT INTO follow_requests
          (requester_id, target_id, status)
         VALUES ($1, $2, 'pending')
         ON CONFLICT (requester_id, target_id)
         DO UPDATE SET
           status = 'pending',
           updated_at = NOW()
         WHERE follow_requests.status = 'rejected'
         RETURNING id`,
        [me, target]
      );

      if (!request.rowCount) {
        const pending = await db.query(
          `SELECT id FROM follow_requests
           WHERE requester_id = $1
           AND target_id = $2
           AND status = 'pending'`,
          [me, target]
        );

        if (pending.rowCount) {
          return res.json({
            following: false,
            requested: true,
            message: "Tu solicitud ya está pendiente."
          });
        }

        return res.status(409).json({
          error: "No se pudo crear la solicitud."
        });
      }

      await db.query(
        `INSERT INTO notifications (recipient_id, actor_id, type)
         VALUES ($1, $2, 'follow_request')`,
        [target, me]
      );

      return res.json({
        following: false,
        requested: true,
        message: "Solicitud enviada."
      });
    }

    // Cuenta pública: seguir directamente
    await db.query(
      `INSERT INTO follows (follower_id, following_id)
       VALUES ($1, $2)
       ON CONFLICT DO NOTHING`,
      [me, target]
    );

    await db.query(
      `INSERT INTO notifications (recipient_id, actor_id, type)
       VALUES ($1, $2, 'follow')`,
      [target, me]
    );

    return res.json({
      following: true,
      requested: false,
      message: "Ahora sigues a este usuario."
    });

  } catch (error) {
    console.error("Error al seguir:", error);
    res.status(500).json({
      error: "No se pudo procesar el seguimiento."
    });
  }
});

// ======================================
// CANCELAR SOLICITUD
// ======================================

router.delete("/users/:id/follow-request", requireAuth, async (req, res) => {
  try {
    await db.query(
      `DELETE FROM follow_requests
       WHERE requester_id = $1
       AND target_id = $2
       AND status = 'pending'`,
      [req.user.id, req.params.id]
    );

    res.json({
      requested: false,
      message: "Solicitud cancelada."
    });

  } catch (error) {
    console.error(error);
    res.status(500).json({
      error: "No se pudo cancelar la solicitud."
    });
  }
});

// ======================================
// VER SOLICITUDES RECIBIDAS
// ======================================

router.get("/follow-requests", requireAuth, async (req, res) => {
  try {
    const result = await db.query(
      `SELECT
         fr.id,
         fr.requester_id,
         fr.created_at,
         u.username,
         u.display_name,
         u.avatar_url
       FROM follow_requests fr
       JOIN users u ON u.id = fr.requester_id
       WHERE fr.target_id = $1
       AND fr.status = 'pending'
       ORDER BY fr.created_at DESC
       LIMIT 100`,
      [req.user.id]
    );

    res.json({
      requests: result.rows
    });

  } catch (error) {
    console.error(error);
    res.status(500).json({
      error: "No se pudieron cargar las solicitudes."
    });
  }
});

// ======================================
// ACEPTAR SOLICITUD
// ======================================

router.post("/follow-requests/:id/accept", requireAuth, async (req, res) => {
  const client = await db.pool?.connect?.();

  // Compatibilidad con el pool exportado directamente
  if (!client) {
    return res.status(500).json({
      error: "La conexión transaccional no está disponible."
    });
  }

  try {
    await client.query("BEGIN");

    const request = await client.query(
      `SELECT id, requester_id, target_id
       FROM follow_requests
       WHERE id = $1
       AND target_id = $2
       AND status = 'pending'
       FOR UPDATE`,
      [req.params.id, req.user.id]
    );

    if (!request.rowCount) {
      await client.query("ROLLBACK");
      return res.status(404).json({
        error: "Solicitud no encontrada."
      });
    }

    const data = request.rows[0];

    await client.query(
      `INSERT INTO follows (follower_id, following_id)
       VALUES ($1, $2)
       ON CONFLICT DO NOTHING`,
      [data.requester_id, data.target_id]
    );

    await client.query(
      `UPDATE follow_requests
       SET status = 'accepted', updated_at = NOW()
       WHERE id = $1`,
      [data.id]
    );

    await client.query(
      `INSERT INTO notifications (recipient_id, actor_id, type)
       VALUES ($1, $2, 'follow_accepted')`,
      [data.requester_id, data.target_id]
    );

    await client.query("COMMIT");

    res.json({
      accepted: true,
      message: "Solicitud aceptada."
    });

  } catch (error) {
    await client.query("ROLLBACK");
    console.error(error);
    res.status(500).json({
      error: "No se pudo aceptar la solicitud."
    });
  } finally {
    client.release();
  }
});

// ======================================
// RECHAZAR SOLICITUD
// ======================================

router.post("/follow-requests/:id/reject", requireAuth, async (req, res) => {
  try {
    const result = await db.query(
      `UPDATE follow_requests
       SET status = 'rejected', updated_at = NOW()
       WHERE id = $1
       AND target_id = $2
       AND status = 'pending'
       RETURNING id`,
      [req.params.id, req.user.id]
    );

    if (!result.rowCount) {
      return res.status(404).json({
        error: "Solicitud no encontrada."
      });
    }

    res.json({
      rejected: true,
      message: "Solicitud rechazada."
    });

  } catch (error) {
    console.error(error);
    res.status(500).json({
      error: "No se pudo rechazar la solicitud."
    });
  }
});

// ======================================
// DEJAR DE SEGUIR
// ======================================

router.delete("/users/:id/follow", requireAuth, async (req, res) => {
  try {
    await db.query(
      `DELETE FROM follows
       WHERE follower_id = $1
       AND following_id = $2`,
      [req.user.id, req.params.id]
    );

    res.json({
      following: false
    });

  } catch (error) {
    console.error(error);
    res.status(500).json({
      error: "No se pudo dejar de seguir."
    });
  }
});

// ======================================
// DAR LIKE
// ======================================

router.post("/posts/:id/like", requireAuth, async (req, res) => {
  try {
    const post = await db.query(
      "SELECT id, user_id FROM posts WHERE id = $1",
      [req.params.id]
    );

    if (!post.rowCount) {
      return res.status(404).json({
        error: "Publicación no encontrada."
      });
    }

    const result = await db.query(
      `INSERT INTO post_likes (user_id, post_id)
       VALUES ($1, $2)
       ON CONFLICT DO NOTHING
       RETURNING id`,
      [req.user.id, req.params.id]
    );

    if (result.rowCount && post.rows[0].user_id !== req.user.id) {
      await db.query(
        `INSERT INTO notifications
         (recipient_id, actor_id, type, post_id)
         VALUES ($1, $2, 'like', $3)`,
        [post.rows[0].user_id, req.user.id, req.params.id]
      );
    }

    res.json({ liked: true });

  } catch (error) {
    console.error(error);
    res.status(500).json({
      error: "No se pudo dar me gusta."
    });
  }
});

// ======================================
// QUITAR LIKE
// ======================================

router.delete("/posts/:id/like", requireAuth, async (req, res) => {
  try {
    await db.query(
      `DELETE FROM post_likes
       WHERE user_id = $1 AND post_id = $2`,
      [req.user.id, req.params.id]
    );

    res.json({ liked: false });

  } catch (error) {
    console.error(error);
    res.status(500).json({
      error: "No se pudo quitar el me gusta."
    });
  }
});

// ======================================
// COMENTAR
// ======================================

router.post("/posts/:id/comments", requireAuth, async (req, res) => {
  try {
    const content = req.body.content;

    if (
      typeof content !== "string" ||
      !content.trim() ||
      content.length > 1000
    ) {
      return res.status(400).json({
        error: "Comentario no válido."
      });
    }

    const post = await db.query(
      "SELECT id, user_id FROM posts WHERE id = $1",
      [req.params.id]
    );

    if (!post.rowCount) {
      return res.status(404).json({
        error: "Publicación no encontrada."
      });
    }

    const result = await db.query(
      `INSERT INTO comments (user_id, post_id, content)
       VALUES ($1, $2, $3)
       RETURNING id, content, created_at`,
      [req.user.id, req.params.id, content.trim()]
    );

    if (post.rows[0].user_id !== req.user.id) {
      await db.query(
        `INSERT INTO notifications
         (recipient_id, actor_id, type, post_id)
         VALUES ($1, $2, 'comment', $3)`,
        [post.rows[0].user_id, req.user.id, req.params.id]
      );
    }

    res.status(201).json({
      comment: result.rows[0]
    });

  } catch (error) {
    console.error(error);
    res.status(500).json({
      error: "No se pudo publicar el comentario."
    });
  }
});

// ======================================
// VER COMENTARIOS
// ======================================

router.get("/posts/:id/comments", requireAuth, async (req, res) => {
  try {
    const result = await db.query(
      `SELECT
         c.id,
         c.content,
         c.created_at,
         u.id AS user_id,
         u.username,
         u.display_name,
         u.avatar_url
       FROM comments c
       JOIN users u ON u.id = c.user_id
       WHERE c.post_id = $1
       ORDER BY c.created_at ASC
       LIMIT 100`,
      [req.params.id]
    );

    res.json({
      comments: result.rows
    });

  } catch (error) {
    console.error(error);
    res.status(500).json({
      error: "No se pudieron cargar los comentarios."
    });
  }
});

module.exports = router;
