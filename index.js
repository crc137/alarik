const DATA_DIR = path.join(__dirname, 'data');
const SESSIONS_FILE = path.join(DATA_DIR, 'sessions.json');
fs.mkdirSync(DATA_DIR, { recursive: true });

let sessions = {};
try { sessions = JSON.parse(fs.readFileSync(SESSIONS_FILE, 'utf8')); } catch {}

let saveTimer = null;
function saveSessions() {
  clearTimeout(saveTimer);
  saveTimer = setTimeout(() => {
    const tmp = SESSIONS_FILE + '.tmp';
    fs.writeFileSync(tmp, JSON.stringify(sessions));
    fs.renameSync(tmp, SESSIONS_FILE);
  }, 500);
}

bot.use((ctx, next) => {
  const key = ctx.chat?.id ?? ctx.from?.id;
  if (key == null) return next();
  ctx.session = sessions[key] ?? {};
  return next().finally(() => {
    if (ctx.session !== undefined) {
      sessions[key] = ctx.session;
      saveSessions();
    }
  });
});

function flush() { clearTimeout(saveTimer); fs.writeFileSync(SESSIONS_FILE, JSON.stringify(sessions)); }
process.on('SIGTERM', () => { flush(); process.exit(0); });
process.on('SIGINT', () => { flush(); process.exit(0); });
