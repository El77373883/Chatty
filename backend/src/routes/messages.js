
const express = require("express");
const db = require("../db");
const { requireAuth } = require("../middleware/auth");

const router = express.Router();

// Crear o recuperar conversación con otro usuario
router.post("/conversations", requireAuth, async (req, res) => {
  const client = await db.pool.connect();

  try {
    const otherUser = req.body.user_id;
    const me = req.user.id;

    if (!otherUser || otherUser === me) {
      return res.status(400).json({ error: "Usuario destinatario no válido." });
    }

    await client.query("BEGIN");

    const exists = await client.query(
      "SELECT id FROM users WHERE id = $1",
      [otherUser]
    );

    if (!exists.rowCount) {
      await client.query("ROLLBACK");
      return res.status(404).json({ error: "Usuario no encontrado." });
    }

    const previous = await client.query(
      `SELECT c.id
       FROM conversations c
       JOIN conversation_members a ON a.conversation_id = c.id
       JOIN conversation_members b ON b.conversation_id = c.id
       WHERE a.user_id = $1 AND b.user_id = $2
         AND (SELECT COUNT(*) FROM conversation_members
              WHERE conversation_id = c.id) = 2
       LIMIT 1`,
      [me, otherUser]
    );

    if (previous.rowCount) {
      await client.query("COMMIT");
      return res.json({ conversation_id: previous.rows[0].id });
    }

    const created = await client.query(
      "INSERT INTO conversations DEFAULT VALUES RETURNING id"
    );

    const conversationId = created.rows[0].id;

    await client.query(
      `INSERT INTO conversation_members (conversation_id, user_id)
       VALUES ($1, $2), ($1, $3)`,
      [conversationId, me, otherUser]
    );

    await client.query("COMMIT");

    res.status(201).json({ conversation_id: conversationId });
  } catch (error) {
    await client.query("ROLLBACK");
    console.error(error);
    res.status(500).json({ error: "No se pudo crear la conversación." });
  } finally {
    client.release();
  }
});

// Listar conversaciones  (?lista=normal | archivados | ocultos)
router.get("/conversations", requireAuth, async (req, res) => {
  try {
    const lista = String(req.query.lista || "normal");
    const filtro =
      lista === "archivados"
        ? "mine.archived = TRUE AND mine.hidden = FALSE"
        : lista === "ocultos"
        ? "mine.hidden = TRUE"
        : "mine.archived = FALSE AND mine.hidden = FALSE";

    const result = await db.query(
      `SELECT * FROM (
         SELECT c.id, c.created_at,
                mine.archived, mine.hidden, mine.deleted_at,
                other.id AS user_id,
                other.username,
                other.display_name,
                other.avatar_url,
                other.is_verified,
                other.is_admin,
                (CASE WHEN other.plaque_enabled THEN other.active_plaque END) AS plaque,
                (SELECT content FROM messages m
                 WHERE m.conversation_id = c.id
                   AND m.created_at > COALESCE(mine.deleted_at, '-infinity')
                 ORDER BY m.created_at DESC LIMIT 1) AS last_message,
                (SELECT created_at FROM messages m
                 WHERE m.conversation_id = c.id
                   AND m.created_at > COALESCE(mine.deleted_at, '-infinity')
                 ORDER BY m.created_at DESC LIMIT 1) AS last_message_at
         FROM conversation_members mine
         JOIN conversations c ON c.id = mine.conversation_id
         JOIN conversation_members theirs
           ON theirs.conversation_id = c.id AND theirs.user_id <> $1
         JOIN users other ON other.id = theirs.user_id
         WHERE mine.user_id = $1 AND ${filtro}
       ) t
       WHERE t.deleted_at IS NULL OR t.last_message_at IS NOT NULL
       ORDER BY last_message_at DESC NULLS LAST`,
      [req.user.id]
    );

    res.json({ conversations: result.rows });
  } catch (error) {
    console.error(error);
    res.status(500).json({ error: "No se pudieron cargar los mensajes." });
  }
});

// Archivar / ocultar una conversación (solo para mí)
router.patch("/conversations/:id/settings", requireAuth, async (req, res) => {
  try {
    const { archived, hidden } = req.body || {};
    const campos = [];
    const valores = [];

    if (archived !== undefined) {
      if (typeof archived !== "boolean") {
        return res.status(400).json({ error: "Valor no válido." });
      }
      valores.push(archived);
      campos.push(`archived = $${valores.length}`);
    }
    if (hidden !== undefined) {
      if (typeof hidden !== "boolean") {
        return res.status(400).json({ error: "Valor no válido." });
      }
      valores.push(hidden);
      campos.push(`hidden = $${valores.length}`);
    }
    if (!campos.length) {
      return res.status(400).json({ error: "No hay cambios." });
    }

    valores.push(req.params.id, req.user.id);
    const result = await db.query(
      `UPDATE conversation_members SET ${campos.join(", ")}
       WHERE conversation_id = $${valores.length - 1}::uuid
         AND user_id = $${valores.length}::uuid`,
      valores
    );

    if (!result.rowCount) {
      return res.status(404).json({ error: "Conversación no encontrada." });
    }
    res.json({ saved: true });
  } catch (error) {
    console.error(error);
    res.status(500).json({ error: "No se pudo actualizar el chat." });
  }
});

// Eliminar el chat (solo para mí; la otra persona lo conserva)
router.delete("/conversations/:id", requireAuth, async (req, res) => {
  try {
    const result = await db.query(
      `UPDATE conversation_members
       SET deleted_at = NOW(), archived = FALSE, hidden = FALSE
       WHERE conversation_id = $1::uuid AND user_id = $2::uuid`,
      [req.params.id, req.user.id]
    );
    if (!result.rowCount) {
      return res.status(404).json({ error: "Conversación no encontrada." });
    }
    res.json({ deleted: true });
  } catch (error) {
    console.error(error);
    res.status(500).json({ error: "No se pudo eliminar el chat." });
  }
});

// Obtener mensajes
router.get("/conversations/:id", requireAuth, async (req, res) => {
  try {
    const member = await db.query(
      `SELECT deleted_at FROM conversation_members
       WHERE conversation_id = $1 AND user_id = $2`,
      [req.params.id, req.user.id]
    );

    if (!member.rowCount) {
      return res.status(403).json({ error: "No tienes acceso a esta conversación." });
    }

    const desde = member.rows[0].deleted_at || "1970-01-01";

    const result = await db.query(
      `SELECT m.id, m.content, m.created_at,
              m.sender_id, u.username, u.display_name
       FROM messages m
       JOIN users u ON u.id = m.sender_id
       WHERE m.conversation_id = $1
         AND m.created_at > $2
       ORDER BY m.created_at ASC
       LIMIT 200`,
      [req.params.id, desde]
    );

    res.json({ messages: result.rows });
  } catch (error) {
    console.error(error);
    res.status(500).json({ error: "No se pudieron cargar los mensajes." });
  }
});

// Enviar mensaje
router.post("/conversations/:id", requireAuth, async (req, res) => {
  try {
    const content = req.body.content;

    if (
      typeof content !== "string" ||
      !content.trim() ||
      content.length > 4000
    ) {
      return res.status(400).json({ error: "Mensaje no válido." });
    }

    const member = await db.query(
      `SELECT 1 FROM conversation_members
       WHERE conversation_id = $1 AND user_id = $2`,
      [req.params.id, req.user.id]
    );

    if (!member.rowCount) {
      return res.status(403).json({ error: "No tienes acceso a esta conversación." });
    }

    const result = await db.query(
      `INSERT INTO messages (conversation_id, sender_id, content)
       VALUES ($1, $2, $3)
       RETURNING id, conversation_id, sender_id, content, created_at`,
      [req.params.id, req.user.id, content.trim()]
    );

    // Un mensaje nuevo saca la conversación del archivo de la otra persona
    await db.query(
      `UPDATE conversation_members SET archived = FALSE
       WHERE conversation_id = $1 AND user_id <> $2`,
      [req.params.id, req.user.id]
    );

    res.status(201).json({ message: result.rows[0] });
  } catch (error) {
    console.error(error);
    res.status(500).json({ error: "No se pudo enviar el mensaje." });
  }
});

module.exports = router;
