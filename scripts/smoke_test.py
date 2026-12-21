"""Exercise the public Express service end-to-end (standard library only)."""
import json
import os
import urllib.parse
import urllib.request
import urllib.error

BASE = os.getenv("FRONTEND_URL", "http://127.0.0.1:3000")

def get(path):
    with urllib.request.urlopen(BASE + path, timeout=10) as response:
        return response.status, response.read().decode()

class NoRedirect(urllib.request.HTTPRedirectHandler):
    def redirect_request(self, req, fp, code, msg, headers, newurl):
        return None

def post(values):
    data = urllib.parse.urlencode(values).encode()
    req = urllib.request.Request(BASE + "/register", data=data)
    opener = urllib.request.build_opener(NoRedirect)
    try:
        with opener.open(req, timeout=10) as response:
            return response.status, response.headers, response.read().decode()
    except urllib.error.HTTPError as response:
        return response.code, response.headers, response.read().decode()

status, body = get("/")
assert status == 200 and "Join a workshop" in body
print("PASS  GET / : form displayed")
status, body = get("/api")
assert status == 200 and any(x["id"] == "docker" for x in json.loads(body))
print("PASS  GET /api : Flask workshop JSON returned")
status, headers, body = post({"name": "Demo Student", "email": "demo@example.test", "workshop": "docker"})
assert status == 303 and headers["Location"] == "/success"
print("PASS  POST /register : 303 redirect after Flask saves data")
status, body = get("/success")
assert status == 200 and "Data submitted successfully" in body
print("PASS  GET /success : success message")
status, headers, body = post({"name": "Demo Student", "email": "invalid", "workshop": "docker"})
assert status == 400 and "Enter a valid email address" in body and "Join a workshop" in body
print("PASS  Invalid POST : HTTP 400, error on same form")
print("All 5 end-to-end checks passed.")
