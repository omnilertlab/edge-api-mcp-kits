# Domain Trust pre-send gate (OmniLertLab RapidAPI)
# Run: RAPIDAPI_KEY=<your key> python3 domain-trust-gate.py
# Listing: https://rapidapi.com/omnilertlab/api/omnilertlab-domain-trust?utm_source=github&utm_medium=distribution&utm_campaign=rapidapi-domain-trust-guide
import os, requests

BASE, KEY = "https://omnilertlab-domain-trust.p.rapidapi.com", os.environ["RAPIDAPI_KEY"]

def get(path: str, **params) -> dict:
    r = requests.get(f"{BASE}{path}", params=params,
                     headers={"X-RapidAPI-Key": KEY, "X-RapidAPI-Host": "omnilertlab-domain-trust.p.rapidapi.com"}, timeout=30)
    if r.status_code == 429:
        raise RuntimeError("Tier exhausted — upgrade or wait")
    r.raise_for_status()
    return r.json()["data"]

check = get("/v1/email/verify", email="test@gmail.com")
sendable = (check["syntaxValid"] and not check["disposable"]
            and check["deliverabilityScore"] >= 70)
print({"sendable": sendable, "score": check["deliverabilityScore"],
       "reason": check["reason"]})

audit = get("/v1/domain/audit", domain="google.com")
print({"score": audit["score"], "fixes": audit["fixes"]})
