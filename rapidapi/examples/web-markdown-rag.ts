// Web Markdown -> heading-aware RAG chunks (OmniLertLab RapidAPI)
// Run: RAPIDAPI_KEY=<your key> npx tsx web-markdown-rag.ts
// Listing: https://rapidapi.com/omnilertlab/api/omnilertlab-web-markdown?utm_source=github&utm_medium=distribution&utm_campaign=rapidapi-web-markdown-rag
const BASE = "https://omnilertlab-web-markdown.p.rapidapi.com";
const KEY = process.env.RAPIDAPI_KEY!;

interface MarkdownResult {
  url: string; canonical: string; title: string; markdown: string;
  wordCount: number; tokenEstimate: number; links: string[];
}

async function toMarkdown(url: string): Promise<MarkdownResult> {
  const res = await fetch(`${BASE}/v1/markdown?url=${encodeURIComponent(url)}`, {
    headers: { "X-RapidAPI-Key": KEY, "X-RapidAPI-Host": "omnilertlab-web-markdown.p.rapidapi.com" },
  });
  if (res.status === 429) throw new Error("Tier exhausted — upgrade or wait");
  if (!res.ok) throw new Error(`HTTP ${res.status}: ${await res.text()}`);
  return (await res.json()).data as MarkdownResult;
}

// Heading-aware chunking: keep each section with its heading so
// retrieved chunks stay self-describing.
function chunk(markdown: string, maxChars = 4000): string[] {
  const sections = markdown.split(/(?=^#{1,3}\s)/m).filter(Boolean);
  const chunks: string[] = [];
  let current = "";
  for (const s of sections) {
    if (current.length + s.length > maxChars && current) {
      chunks.push(current); current = s;
    } else current += s;
  }
  if (current) chunks.push(current);
  return chunks.flatMap(c =>
    c.length <= maxChars ? [c] : c.match(new RegExp(`.{1,${maxChars}}`, "gs")) ?? []);
}

const page = await toMarkdown("https://example.com");
for (const [i, text] of chunk(page.markdown).entries()) {
  // embed(text) and upsert with metadata:
  console.log({ source: page.canonical, title: page.title, chunk: i, chars: text.length });
}
