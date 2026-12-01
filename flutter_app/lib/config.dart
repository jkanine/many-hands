/// The AI assistant talks to your Cloudflare Worker (the same one the website uses).
/// The Worker holds the model key; nothing secret lives in this app.
/// Build with a different address using:  --dart-define=CHAT_ENDPOINT=https://your-worker.workers.dev
const String chatEndpoint = String.fromEnvironment(
  'CHAT_ENDPOINT',
  defaultValue: 'https://many-hands-chat.jmielk92.workers.dev',
);

const String communityName = String.fromEnvironment('COMMUNITY_NAME', defaultValue: 'Eastside Community Food Bank');
