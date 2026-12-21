import os
import re
import sqlite3
from pathlib import Path
from flask import Flask, jsonify, request

app = Flask(__name__)
app.config["MAX_CONTENT_LENGTH"] = 16 * 1024
DATABASE = Path(os.getenv("DATABASE_PATH", "data/registrations.db"))
WORKSHOPS = {"linux": "Linux Basics", "python": "Python & Bash", "flask": "Flask & MongoDB", "docker": "Docker"}


def init_database():
    DATABASE.parent.mkdir(parents=True, exist_ok=True)
    with sqlite3.connect(DATABASE) as conn:
        conn.execute("""CREATE TABLE IF NOT EXISTS registrations
            (id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT NOT NULL,
            email TEXT NOT NULL, workshop TEXT NOT NULL)""")


@app.get("/health")
def health():
    return jsonify(status="ok", service="backend")


@app.get("/api")
def api():
    return jsonify([{"id": key, "title": title} for key, title in WORKSHOPS.items()])


@app.post("/submit")
def submit():
    data = request.get_json(silent=True)
    if not isinstance(data, dict):
        return jsonify(error="Send a JSON object."), 400
    values = [data.get(key) for key in ("name", "email", "workshop")]
    if not all(isinstance(value, str) for value in values):
        return jsonify(error="All fields are required."), 400
    name, email, workshop = (value.strip() for value in values)
    if not 2 <= len(name) <= 80:
        return jsonify(error="Enter a name between 2 and 80 characters."), 400
    if len(email) > 254 or not re.fullmatch(r"[^\s@]+@[^\s@]+\.[^\s@]+", email):
        return jsonify(error="Enter a valid email address."), 400
    if workshop not in WORKSHOPS:
        return jsonify(error="Choose a valid workshop."), 400
    try:
        init_database()
        with sqlite3.connect(DATABASE) as conn:
            cursor = conn.execute(
                "INSERT INTO registrations (name, email, workshop) VALUES (?, ?, ?)",
                (name, email, workshop),
            )
            registration_id = cursor.lastrowid
        return jsonify(message="Data submitted successfully", id=registration_id), 201
    except sqlite3.Error:
        app.logger.exception("Could not save registration")
        return jsonify(error="Could not save registration. Please try again."), 503


if __name__ == "__main__":
    init_database()
    app.run(host="0.0.0.0", port=int(os.getenv("PORT", "5000")))
