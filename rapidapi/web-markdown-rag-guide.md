# Webpage to Markdown for RAG ingestion

Listing: https://rapidapi.com/omnilertlab/api/omnilertlab-web-markdown?utm_source=github&utm_medium=distribution&utm_campaign=rapidapi-web-markdown-rag

`GET /v1/markdown?url=...` converts a public webpage to clean Markdown
(headings, links, tables, code blocks) and returns `wordCount` and
`tokenEstimate`, which makes budgeting chunks before embedding easy.
`GET /v1/ai-audit?url=...` scores how readable a page is to AI crawlers
(llms.txt, robots.txt AI rules, JSON-LD, Open Graph, Schema.org).

Subscribe on the listing, set `RAPIDAPI_KEY` to your RapidAPI key, and
call `https://omnilertlab-web-markdown.p.rapidapi.com` with headers `X-RapidAPI-Key: $RAPIDAPI_KEY`
and `X-RapidAPI-Host: omnilertlab-web-markdown.p.rapidapi.com`.
RapidAPI quotas (verify on listing): BASIC $0 — 25/day hard limit;
PRO $12/mo — 10,000/month; ULTRA $39/mo — 50,000/month;
MEGA $89/mo — 150,000/month. All hard limit (no per-request overage shown).

## TypeScript

```ts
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
```

## Python

```python
import os, re, requests

BASE, KEY = "https://omnilertlab-web-markdown.p.rapidapi.com", os.environ["RAPIDAPI_KEY"]

def to_markdown(url: str) -> dict:
    r = requests.get(f"{BASE}/v1/markdown", params={"url": url},
                     headers={"X-RapidAPI-Key": KEY, "X-RapidAPI-Host": "omnilertlab-web-markdown.p.rapidapi.com"}, timeout=30)
    if r.status_code == 429:
        raise RuntimeError("Tier exhausted — upgrade or wait")
    r.raise_for_status()
    return r.json()["data"]

def chunk(markdown: str, max_chars: int = 4000) -> list[str]:
    sections = [s for s in re.split(r"(?=^#{1,3}\s)", markdown, flags=re.M) if s]
    chunks, current = [], ""
    for s in sections:
        if len(current) + len(s) > max_chars and current:
            chunks.append(current); current = s
        else:
            current += s
    if current:
        chunks.append(current)
    out = []
    for c in chunks:
        out += [c[i:i + max_chars] for i in range(0, len(c), max_chars)] or [c]
    return out

page = to_markdown("https://example.com")
for i, text in enumerate(chunk(page["markdown"])):
    print({"source": page["canonical"], "title": page["title"],
           "chunk": i, "chars": len(text)})  # embed + upsert here
```

## RAG recipe notes

- Store `canonical`, `title` and chunk index as metadata so answers can
  cite the source page and section.
- Use `tokenEstimate` to skip or split oversized pages before paying
  embedding costs; re-fetch on a schedule and compare a hash of
  `markdown` to re-embed only changed pages.
- Run `/v1/ai-audit` on your own docs site to find missing llms.txt /
  structured-data signals before blaming the retriever.
