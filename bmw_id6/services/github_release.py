import requests
OWNER, REPO = "roadray", "BMW-ID6-MEDIA-CENTER"
def latest_release():
    url = f"https://api.github.com/repos/{OWNER}/{REPO}/releases/latest"
    r = requests.get(url, headers={"User-Agent":"BMW-ID6-MEDIA-CENTER",
                                   "Accept":"application/vnd.github+json"}, timeout=10)
    r.raise_for_status()
    d = r.json()
    return {"tag": d.get("tag_name","unknown"), "url": d.get("html_url",""),
            "notes": d.get("body","")}
