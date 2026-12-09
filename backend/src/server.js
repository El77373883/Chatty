require("dotenv").config();

const express = require("express");
const cors = require("cors");
const helmet = require("helmet");
const path = require("path");
const fs = require("fs");

const authRoutes = require("./routes/auth");
const postRoutes = require("./routes/posts");
const mediaRoutes = require("./routes/media");
const socialRoutes = require("./routes/social");
const storiesRoutes = require("./routes/stories");
const usersRoutes = require("./routes/users");
const notificationsRoutes = require("./routes/notifications");
const messagesRoutes = require("./routes/messages");
const searchRoutes = require("./routes/search");
const profileRoutes = require("./routes/profile");
const tiendaRoutes = require("./routes/tienda");
const presenceRoutes = require("./routes/presence");

if (!process.env.JWT_SECRET || process.env.JWT_SECRET.length < 32) {
  throw new Error("JWT_SECRET debe tener al menos 32 caracteres.");
}

if (!process.env.DATABASE_URL) {
  throw new Error("Falta DATABASE_URL.");
}

const app = express();
const PORT = Number(process.env.PORT || 3000);
const uploadDir = process.env.UPLOAD_DIR || path.join(process.cwd(), "uploads");

fs.mkdirSync(uploadDir, { recursive: true });

app.set("trust proxy", 1);

app.use(helmet({
  crossOriginResourcePolicy: { policy: "cross-origin" }
}));

app.use(cors({
  origin: process.env.CORS_ORIGIN
    ? process.env.CORS_ORIGIN.split(",")
    : false
}));

app.use(express.json({ limit: "1mb" }));

app.get("/health", (req, res) => {
  res.json({ status: "ok", app: "Chatty API" });
});

app.use("/api/auth", authRoutes);
app.use("/api/posts", postRoutes);
app.use("/api/media", mediaRoutes);
app.use("/api", socialRoutes);
app.use("/api/stories", storiesRoutes);
app.use("/api/users", usersRoutes);
app.use("/api/notifications", notificationsRoutes);
app.use("/api/messages", messagesRoutes);
app.use("/api/search", searchRoutes);
app.use("/api/profile", profileRoutes);
app.use("/api/shop", tiendaRoutes);
app.use("/api/presence", presenceRoutes);

app.use("/uploads", express.static(uploadDir, {
  dotfiles: "deny",
  index: false,
  maxAge: "7d"
}));

app.use((req, res) => {
  res.status(404).json({ error: "Ruta no encontrada." });
});

app.use((error, req, res, next) => {
  console.error(error);
  res.status(500).json({ error: "Error interno del servidor." });
});

app.listen(PORT, "0.0.0.0", () => {
  console.log(`Chatty API funcionando en el puerto ${PORT}`);
});
