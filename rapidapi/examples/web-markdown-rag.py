# Web Markdown -> heading-aware RAG chunks (OmniLertLab RapidAPI)
# Run: RAPIDAPI_KEY=<your key> python3 web-markdown-rag.py
# Listing: https://rapidapi.com/omnilertlab/api/omnilertlab-web-markdown?utm_source=github&utm_medium=distribution&utm_campaign=rapidapi-web-markdown-rag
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
