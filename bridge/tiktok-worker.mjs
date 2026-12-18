import fs from "node:fs";
import os from "node:os";
import path from "node:path";
import readline from "node:readline";
import { createRequire } from "node:module";
import { fileURLToPath } from "node:url";

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const require = createRequire(import.meta.url);

function emit(type, payload) {
  process.stdout.write(`${JSON.stringify({ type, payload })}\n`);
}

function loadTikTokModule() {
  const candidates = [
    path.join(__dirname, "node_modules", "tiktok-live-connector", "dist", "index.cjs"),
    path.join(__dirname, "node_modules", "tiktok-live-connector"),
    path.join(os.homedir(), "Desktop", "mystic_live_scroll_v6", "node_modules", "tiktok-live-connector")
  ];
  for (const candidate of candidates) {
    if (fs.existsSync(candidate)) {
      return require(candidate);
    }
  }
  return require("tiktok-live-connector");
}

function cleanName(value) {
  const raw = String(value || "Invitado").trim();
  const safe = typeof raw.toWellFormed === "function" ? raw.toWellFormed() : raw;
  return Array.from(safe).slice(0, 32).join("") || "Invitado";
}

function isValidAvatarUrl(rawUrl) {
  return Boolean(
    typeof rawUrl === "string" &&
      rawUrl &&
      (/^https?:\/\//i.test(rawUrl) || /^data:image\//i.test(rawUrl))
  );
}

function pickBestImageUrl(imageField) {
  if (!imageField) return "";
  if (typeof imageField === "string") return isValidAvatarUrl(imageField) ? imageField : "";
  const list = Array.isArray(imageField.urlList)
    ? imageField.urlList
    : Array.isArray(imageField.url)
      ? imageField.url
      : [];
  const valid = list.filter((u) => isValidAvatarUrl(u));
  return (
    valid.find((u) => /\.(jpe?g|png|webp)(\?|$)/i.test(u)) ||
    valid[0] ||
    ""
  );
}

function extractAvatarUrl(source) {
  if (!source || typeof source !== "object") return null;
  const fields = [
    source.avatarLarger,
    source.avatarLarge,
    source.profilePictureLarge,
    source.avatarMedium,
    source.profilePictureMedium,
    source.profilePictureUrl,
    source.profilePicture,
    source.avatarThumb,
    source.avatarUrl
  ];
  for (const field of fields) {
    const url = pickBestImageUrl(field);
    if (url) return url;
  }
  return null;
}

function cleanIdToken(val) {
  if (val === undefined || val === null) return "";
  const s = String(val).trim();
  if (!s || s === "0" || s === "null" || s === "undefined") return "";
  return s.slice(0, 80);
}

function cleanHandleToken(val) {
  if (typeof val !== "string") return "";
  return val.trim().replace(/^@+/, "").toLowerCase().slice(0, 64);
}

function extractViewer(data = {}) {
  const candidates = [data.user, data.sender, data.liker, data].filter((x) => x && typeof x === "object");
  let username = "";
  let userId = "";
  let uniqueId = "";
  let avatarUrl = null;

  for (const src of candidates) {
    if (!username) {
      const rawName = src.nickname || src.uniqueId || src.displayId || src.name;
      if (typeof rawName === "string" && rawName.trim()) username = cleanName(rawName);
    }
    if (!uniqueId) {
      const candidateHandle = cleanHandleToken(src.displayId) || cleanHandleToken(src.uniqueId);
      if (candidateHandle) {
        uniqueId = candidateHandle;
      }
    }
    if (!userId) {
      // Never read envelope data.id as userId; only use explicit user IDs or nested user objects
      const rawId =
        cleanIdToken(src.userId) ||
        cleanIdToken(src.userIdStr) ||
        (src !== data ? cleanIdToken(src.id) : "") ||
        cleanIdToken(src.secUid);
      if (rawId) {
        userId = rawId;
      }
    }
    if (!avatarUrl) {
      avatarUrl = extractAvatarUrl(src);
    }
  }

  const canonicalId =
    userId ||
    uniqueId ||
    (username && username !== "Invitado" ? username.toLowerCase() : "guest");

  return {
    id: canonicalId,
    uniqueId,
    username: username || "Invitado",
    avatarUrl
  };
}

let activeConnection = null;
let currentUsername = "";

async function disconnectActive(silent = false) {
  const conn = activeConnection;
  activeConnection = null;
  if (conn) {
    try {
      conn.removeAllListeners?.();
      await conn.disconnect();
    } catch {}
  }
  if (!silent) {
    emit("status", {
      status: "disconnected",
      connected: false,
      username: currentUsername,
      roomId: null,
      message: currentUsername ? `Disconnected from @${currentUsername}` : "Disconnected"
    });
  }
}

function loadDefaultEulerApiKey() {
  const envKey = String(process.env.EULER_API_KEY || "").trim();
  if (envKey) return envKey;
  const candidates = [
    path.join(__dirname, "api-keys.json"),
    path.join(__dirname, "..", "api-keys.json"),
    path.join(os.homedir(), "Desktop", "mystic_live_scroll_v6", "api-keys.json")
  ];
  for (const filePath of candidates) {
    try {
      if (!fs.existsSync(filePath)) continue;
      const parsed = JSON.parse(fs.readFileSync(filePath, "utf8"));
      if (typeof parsed?.eulerApiKey === "string" && parsed.eulerApiKey.trim()) {
        return parsed.eulerApiKey.trim();
      }
    } catch {}
  }
  return "";
}

async function connectTo(username, eulerApiKey) {
  const cleanUser = String(username || "").trim().replace(/^@+/, "");
  if (!cleanUser) {
    emit("status", {
      status: "error",
      connected: false,
      username: "",
      roomId: null,
      message: "Enter a TikTok @username before connecting."
    });
    return;
  }

  await disconnectActive(true);
  currentUsername = cleanUser;

  const resolvedApiKey = String(eulerApiKey || "").trim() || loadDefaultEulerApiKey();

  emit("status", {
    status: "connecting",
    connected: false,
    username: cleanUser,
    roomId: null,
    message: resolvedApiKey
      ? `Connecting to @${cleanUser} (EulerStream active)…`
      : `Connecting to @${cleanUser}…`
  });

  try {
    const { TikTokLiveConnection, WebcastEvent, ControlEvent, SignConfig } = loadTikTokModule();
    if (SignConfig) {
      SignConfig.apiKey = resolvedApiKey || "";
    }

    const opts = { enableExtendedGiftInfo: false };
    if (resolvedApiKey) opts.signApiKey = resolvedApiKey;

    const conn = new TikTokLiveConnection(cleanUser, opts);
    activeConnection = conn;

    conn.on(ControlEvent.CONNECTED, (data) => {
      if (activeConnection !== conn) return;
      emit("status", {
        status: "connected",
        connected: true,
        username: cleanUser,
        roomId: data?.roomId ? String(data.roomId) : null,
        message: `Connected to @${cleanUser}`
      });
    });

    conn.on(ControlEvent.DISCONNECTED, () => {
      if (activeConnection !== conn) return;
      activeConnection = null;
      emit("status", {
        status: "disconnected",
        connected: false,
        username: cleanUser,
        roomId: null,
        message: `Disconnected from @${cleanUser}`
      });
    });

    conn.on(ControlEvent.ERROR, (err) => {
      if (activeConnection !== conn) return;
      const msg = String(err?.exception?.message || err?.info || err?.message || err || "TikTok connection error").slice(0, 140);
      emit("status", {
        status: "error",
        connected: false,
        username: cleanUser,
        roomId: null,
        message: msg
      });
    });

    conn.on(WebcastEvent.MEMBER, (data) => {
      if (activeConnection !== conn) return;
      emit("join", { viewer: extractViewer(data) });
    });

    conn.on(WebcastEvent.LIKE, (data) => {
      if (activeConnection !== conn) return;
      const validCounts = [data?.likeCount, data?.count]
        .map((v) => Number(v))
        .filter((n) => Number.isFinite(n) && n > 0);
      const count = Math.max(1, Math.min(500, Math.round(validCounts[0] ?? 1)));
      emit("like", { viewer: extractViewer(data), count });
    });

    conn.on(WebcastEvent.CHAT, (data) => {
      if (activeConnection !== conn) return;
      const comment = String(data?.comment ?? data?.content ?? data?.text ?? data?.message ?? "").trim().slice(0, 140);
      emit("chat", { viewer: extractViewer(data), comment });
    });

    conn.on(WebcastEvent.SHARE, (data) => {
      if (activeConnection !== conn) return;
      emit("share", { viewer: extractViewer(data) });
    });

    conn.on(WebcastEvent.GIFT, (data) => {
      if (activeConnection !== conn) return;
      const details = data.giftDetails || data.gift || data.extendedGiftInfo || {};
      const giftType = Number(data.giftType ?? details.giftType ?? details.type);
      const isCombo = giftType === 1 || details.combo === true;
      if (isCombo && !data.repeatEnd) return;

      const quantity = Math.max(1, Number(data.repeatCount) || Number(data.comboCount) || 1);
      const unitCoins = Math.max(1, Number(details.diamondCount ?? data.diamondCount) || 1);
      const giftId = data.giftId ?? details.id ?? null;
      const giftName = details.giftName || details.name || data.giftName || `Gift ${giftId || ""}`.trim();
      const giftPictureUrl =
        (typeof details.giftPictureUrl === "string" && details.giftPictureUrl) ||
        pickBestImageUrl(details.giftImage) ||
        pickBestImageUrl(details.image) ||
        pickBestImageUrl(details.icon) ||
        (typeof data.giftPictureUrl === "string" && data.giftPictureUrl) ||
        null;

      emit("gift", {
        viewer: extractViewer(data),
        giftName,
        coins: unitCoins * quantity,
        quantity,
        pictureUrl: giftPictureUrl
      });
    });

    const state = await conn.connect();
    if (activeConnection === conn) {
      emit("status", {
        status: "connected",
        connected: true,
        username: cleanUser,
        roomId: state?.roomId ? String(state.roomId) : null,
        message: `Connected to @${cleanUser}`
      });
    }
  } catch (err) {
    activeConnection = null;
    emit("status", {
      status: "error",
      connected: false,
      username: cleanUser,
      roomId: null,
      message: `Could not connect to @${cleanUser}: ${String(err?.message || err).slice(0, 140)}`
    });
  }
}

const rl = readline.createInterface({ input: process.stdin, crlfDelay: Infinity });
rl.on("line", async (line) => {
  const trimmed = line.trim();
  if (!trimmed) return;
  try {
    const cmd = JSON.parse(trimmed);
    if (cmd.action === "connect") {
      await connectTo(cmd.username, cmd.eulerApiKey);
    } else if (cmd.action === "disconnect") {
      await disconnectActive(false);
    } else if (cmd.action === "quit") {
      await disconnectActive(true);
      process.exit(0);
    }
  } catch (err) {
    emit("system", { message: `Worker parse error: ${String(err?.message || err)}` });
  }
});

emit("status", {
  status: "disconnected",
  connected: false,
  username: "",
  roomId: null,
  message: "Disconnected until you click Connect"
});
