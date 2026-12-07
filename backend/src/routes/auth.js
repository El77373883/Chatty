
const express = require("express");
const bcrypt = require("bcryptjs");
const jwt = require("jsonwebtoken");
const rateLimit = require("express-rate-limit");
const db = require("../db");

const router = express.Router();

const authLimiter = rateLimit({
  windowMs: 15 * 60 * 1000,
  limit: 20,
  standardHeaders: "draft-7",
  legacyHeaders: false,
  message: { error: "Demasiados intentos. Intenta más tarde." }
});

function crearToken(user) {
  return jwt.sign(
    { id: user.id, email: user.email },
    process.env.JWT_SECRET,
    { expiresIn: "7d" }
  );
}

function usuarioPublico(user) {
  return {
    id: user.id,
    display_name: user.display_name,
    username: user.username,
    email: user.email,
    avatar_url: user.avatar_url
  };
}

router.post("/register", authLimiter, async (req, res) => {
  try {
    const { display_name, username, email, password } = req.body;

    if (
      !display_name || !username || !email || !password ||
      typeof display_name !== "string" ||
      typeof username !== "string" ||
      typeof email !== "string" ||
      typeof password !== "string"
    ) {
      return res.status(400).json({ error: "Completa todos los campos." });
    }

    const nombre = display_name.trim();
    const usuario = username.trim().toLowerCase();
    const correo = email.trim().toLowerCase();

    if (nombre.length < 2 || nombre.length > 60) {
      return res.status(400).json({ error: "El nombre debe tener entre 2 y 60 caracteres." });
    }

    if (!/^[a-z0-9_]{3,24}$/.test(usuario)) {
      return res.status(400).json({
        error: "El usuario debe tener entre 3 y 24 caracteres: letras, números o guion bajo."
      });
    }

    if (!/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(correo)) {
      return res.status(400).json({ error: "Correo electrónico no válido." });
    }

    if (password.length < 8 || password.length > 72) {
      return res.status(400).json({ error: "La contraseña debe tener entre 8 y 72 caracteres." });
    }

    const existente = await db.query(
      "SELECT id FROM users WHERE email = $1 OR username = $2",
      [correo, usuario]
    );

    if (existente.rowCount > 0) {
      return res.status(409).json({
        error: "El correo o nombre de usuario ya está registrado."
      });
    }

    const passwordHash = await bcrypt.hash(password, 12);

    const resultado = await db.query(
      `INSERT INTO users (display_name, username, email, password_hash)
       VALUES ($1, $2, $3, $4)
       RETURNING id, display_name, username, email, avatar_url`,
      [nombre, usuario, correo, passwordHash]
    );

    const user = resultado.rows[0];

    return res.status(201).json({
      token: crearToken(user),
      user: usuarioPublico(user)
    });
  } catch (error) {
    if (error.code === "23505") {
      return res.status(409).json({ error: "El correo o usuario ya existe." });
    }

    console.error("Error en registro:", error);
    return res.status(500).json({ error: "No se pudo crear la cuenta." });
  }
});

router.post("/login", authLimiter, async (req, res) => {
  try {
    const { email, password } = req.body;

    if (
      typeof email !== "string" ||
      typeof password !== "string" ||
      !email.trim() ||
      !password
    ) {
      return res.status(400).json({ error: "Ingresa correo y contraseña." });
    }

    const resultado = await db.query(
      `SELECT id, display_name, username, email, avatar_url, password_hash
       FROM users WHERE email = $1`,
      [email.trim().toLowerCase()]
    );

    if (resultado.rowCount === 0) {
      return res.status(401).json({ error: "Correo o contraseña incorrectos." });
    }

    const user = resultado.rows[0];
    const coincide = await bcrypt.compare(password, user.password_hash);

    if (!coincide) {
      return res.status(401).json({ error: "Correo o contraseña incorrectos." });
    }

    return res.json({
      token: crearToken(user),
      user: usuarioPublico(user)
    });
  } catch (error) {
    console.error("Error en login:", error);
    return res.status(500).json({ error: "No se pudo iniciar sesión." });
  }
});

router.get("/me", require("../middleware/auth").requireAuth, async (req, res) => {
  try {
    const resultado = await db.query(
      `SELECT id, display_name, username, email, avatar_url
       FROM users WHERE id = $1`,
      [req.user.id]
    );

    if (resultado.rowCount === 0) {
      return res.status(404).json({ error: "Usuario no encontrado." });
    }

    return res.json({ user: resultado.rows[0] });
  } catch (error) {
    console.error("Error al obtener usuario:", error);
    return res.status(500).json({ error: "No se pudo obtener el perfil." });
  }
});

module.exports = router;
