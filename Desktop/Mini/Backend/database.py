# Language: Python 3
# Framework / Libraries: sqlite3 (Standard Library), datetime, pathlib, typing
# File: Backend/database.py
# Purpose: Manages SQLite tables and CRUD / Gemini tool functions for Assignments,
#          Class Schedules (Lab/Physical/Online), and Unit PDFs with Study Checkpoints.

import sqlite3
from datetime import datetime, timezone
from pathlib import Path
from typing import Any

# Store assignments.db in the exact same directory as database.py
BASE_DIR = Path(__file__).resolve().parent
DB_PATH = BASE_DIR / "assignments.db"


def get_connection() -> sqlite3.Connection:
    """Create and return a SQLite connection configured to return rows as dictionaries."""
    conn = sqlite3.connect(DB_PATH)
    conn.row_factory = sqlite3.Row
    return conn


def init_db() -> None:
    """Create all required tables (assignments, class_schedules, unit_pdfs) on server startup."""
    with get_connection() as conn:
        # 1. Existing Assignments & Study Reminders table
        conn.execute(
            """
            CREATE TABLE IF NOT EXISTS assignments (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                course_code TEXT NOT NULL,
                title TEXT NOT NULL,
                due_date TEXT NOT NULL,
                notes TEXT DEFAULT '',
                is_completed INTEGER DEFAULT 0,
                created_at TEXT NOT NULL
            )
            """
        )

        # 2. Class Schedule table (Lectures, Labs, Physical Halls, and Online links)
        conn.execute(
            """
            CREATE TABLE IF NOT EXISTS class_schedules (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                course_code TEXT NOT NULL,
                unit_name TEXT NOT NULL,
                day_of_week TEXT NOT NULL,
                start_time TEXT NOT NULL,
                end_time TEXT NOT NULL,
                venue_type TEXT NOT NULL,
                venue_detail TEXT DEFAULT '',
                entry_type TEXT NOT NULL DEFAULT 'Class',
                created_at TEXT NOT NULL
            )
            """
        )

        # Safe migration: add entry_type column if it doesn't exist yet
        existing_cols = [
            row["name"]
            for row in conn.execute("PRAGMA table_info(class_schedules)").fetchall()
        ]
        if "entry_type" not in existing_cols:
            conn.execute(
                "ALTER TABLE class_schedules ADD COLUMN entry_type TEXT NOT NULL DEFAULT 'Class'"
            )
        # 3. Unit PDFs & "Where I Left Off" Study Checkpoints table
        conn.execute(
            """
            CREATE TABLE IF NOT EXISTS unit_pdfs (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                course_code TEXT NOT NULL,
                unit_name TEXT NOT NULL,
                title TEXT NOT NULL,
                stored_filename TEXT NOT NULL,
                last_page INTEGER DEFAULT 1,
                total_pages INTEGER DEFAULT 0,
                last_topic_note TEXT DEFAULT 'Not started yet',
                updated_at TEXT NOT NULL
            )
            """
        )
        # --- Add these two blocks directly below unit_pdfs ---
        conn.execute(
            """
            CREATE TABLE IF NOT EXISTS courses (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                course_code TEXT NOT NULL UNIQUE,
                unit_name TEXT NOT NULL,
                is_deleted INTEGER DEFAULT 0,
                deleted_at TEXT,
                created_at TEXT NOT NULL
            )
            """
        )

        conn.execute(
            """
            CREATE TABLE IF NOT EXISTS contacts (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                course_id INTEGER,
                name TEXT NOT NULL,
                role TEXT NOT NULL,
                phone TEXT NOT NULL,
                email TEXT DEFAULT '',
                office_hours TEXT DEFAULT '',
                created_at TEXT NOT NULL,
                FOREIGN KEY (course_id) REFERENCES courses (id)
            )
            """
        )
        conn.commit()


# ==============================================================================
# SECTION A: ASSIGNMENTS & STUDY REMINDERS
# ==============================================================================

def add_assignment(
    course_code: str,
    title: str,
    due_date: str,
    notes: str = "",
) -> dict[str, Any]:
    """Add a new university assignment or study reminder to SQLite.

    Args:
        course_code: Course code such as 'CSC 412' or 'CIT 401'.
        title: Short title of the assignment, CAT, or study reminder.
        due_date: Due or reminder date/time in ISO 8601 format (YYYY-MM-DDTHH:MM:SS).
        notes: Optional instructions, page checkpoint, or study notes.
    """
    now_iso = datetime.now(timezone.utc).isoformat()
    clean_code = course_code.strip().upper()
    clean_title = title.strip()
    clean_due = due_date.strip()

    with get_connection() as conn:
        cursor = conn.execute(
            """
            INSERT INTO assignments (course_code, title, due_date, notes, is_completed, created_at)
            VALUES (?, ?, ?, ?, 0, ?)
            """,
            (clean_code, clean_title, clean_due, notes.strip(), now_iso),
        )
        conn.commit()
        new_id = cursor.lastrowid

    return {
        "status": "created",
        "id": new_id,
        "course_code": clean_code,
        "title": clean_title,
        "due_date": clean_due,
    }


def get_upcoming_assignments(include_completed: bool = False) -> list[dict[str, Any]]:
    """Retrieve university assignments and study reminders ordered chronologically by due date.

    Args:
        include_completed: Set True to include finished tasks; False for active tasks only.
    """
    query = "SELECT * FROM assignments"
    if not include_completed:
        query += " WHERE is_completed = 0"
    query += " ORDER BY due_date ASC"

    with get_connection() as conn:
        rows = conn.execute(query).fetchall()

    return [
        {
            "id": row["id"],
            "course_code": row["course_code"],
            "title": row["title"],
            "due_date": row["due_date"],
            "notes": row["notes"],
            "is_completed": bool(row["is_completed"]),
            "created_at": row["created_at"],
        }
        for row in rows
    ]


def mark_assignment_completed(assignment_id: int) -> dict[str, Any]:
    """Mark an existing assignment or reminder as completed using its numeric ID.

    Args:
        assignment_id: The integer ID of the assignment to mark complete.
    """
    with get_connection() as conn:
        cursor = conn.execute(
            "UPDATE assignments SET is_completed = 1 WHERE id = ?",
            (assignment_id,),
        )
        conn.commit()
        if cursor.rowcount == 0:
            return {"status": "not_found", "id": assignment_id}

    return {"status": "completed", "id": assignment_id}


def update_assignment(
    assignment_id: int,
    course_code: str,
    title: str,
    due_date: str,
    notes: str = "",
) -> dict[str, Any]:
    """Update an existing assignment or reschedule its due date by ID."""
    clean_code = course_code.strip().upper()
    clean_title = title.strip()
    clean_due = due_date.strip()
    clean_notes = notes.strip()

    with get_connection() as conn:
        cursor = conn.execute(
            """
            UPDATE assignments
            SET course_code = ?, title = ?, due_date = ?, notes = ?
            WHERE id = ?
            """,
            (clean_code, clean_title, clean_due, clean_notes, assignment_id),
        )
        conn.commit()
        if cursor.rowcount == 0:
            return {"status": "not_found", "id": assignment_id}

    return {
        "status": "updated",
        "id": assignment_id,
        "course_code": clean_code,
        "title": clean_title,
        "due_date": clean_due,
        "notes": clean_notes,
    }


def delete_assignment(assignment_id: int) -> dict[str, Any]:
    """Permanently delete an assignment or study reminder by its numeric ID."""
    with get_connection() as conn:
        cursor = conn.execute("DELETE FROM assignments WHERE id = ?", (assignment_id,))
        conn.commit()
        if cursor.rowcount == 0:
            return {"status": "not_found", "id": assignment_id}

    return {"status": "deleted", "id": assignment_id}
# ==============================================================================
# SECTION B: CLASS SCHEDULE (LECTURES, LABS, AND ONLINE SESSIONS)
# ==============================================================================

def add_class_schedule(
    course_code: str,
    unit_name: str,
    day_of_week: str,
    start_time: str,
    end_time: str,
    venue_type: str,
    venue_detail: str = "",
    entry_type: str = "Class",
) -> dict[str, Any]:
    """Add a recurring weekly lecture, lab session, or online class to the timetable.

    Args:
        course_code: Course code (e.g., 'CSC 412').
        unit_name: Full name of the course unit (e.g., 'Distributed Systems').
        day_of_week: Day name ('Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday').
        start_time: 24-hour start time in HH:MM format (e.g., '08:00' or '14:00').
        end_time: 24-hour end time in HH:MM format (e.g., '10:00' or '16:00').
        venue_type: Mode/location category: 'Lab', 'Physical', or 'Online'.
        venue_detail: Room/Lab number (e.g., 'ICT Lab 2') or meeting URL (e.g., 'Google Meet').
    """
    now_iso = datetime.now(timezone.utc).isoformat()
    clean_code = course_code.strip().upper()
    clean_day = day_of_week.strip().capitalize()
    clean_type = venue_type.strip().capitalize()
    clean_entry_type = "Exam" if entry_type.strip().lower() == "exam" else "Class"

    with get_connection() as conn:
        cursor = conn.execute(
            """
            INSERT INTO class_schedules (
                course_code, unit_name, day_of_week, start_time, end_time,
                venue_type, venue_detail, entry_type, created_at
            )
            VALUES (?, ?, ?, ?, ?, ?, ?, ?,?)
            """,
            (
                clean_code,
                unit_name.strip(),
                clean_day,
                start_time.strip(),
                end_time.strip(),
                clean_type,
                venue_detail.strip(),
                clean_entry_type,
                now_iso,
            ),
        )
        conn.commit()
        new_id = cursor.lastrowid

    return {
        "status": "created",
        "id": new_id,
        "course_code": clean_code,
        "unit_name": unit_name.strip(),
        "day_of_week": clean_day,
        "start_time": start_time.strip(),
        "end_time": end_time.strip(),
        "venue_type": clean_type,
        "venue_detail": venue_detail.strip(),
        "entry_type": clean_entry_type,
    }


def get_weekly_schedule(day_of_week: str = "") -> list[dict[str, Any]]:
    """Retrieve the student's class timetable, optionally filtered by a specific day.

    Args:
        day_of_week: Optional day filter (e.g., 'Monday'). Leave empty to return the full week.
    """
    with get_connection() as conn:
        if day_of_week.strip():
            rows = conn.execute(
                """
                SELECT * FROM class_schedules
                WHERE LOWER(day_of_week) = LOWER(?)
                ORDER BY start_time ASC
                """,
                (day_of_week.strip(),),
            ).fetchall()
        else:
            # Sort Monday -> Sunday chronologically, then by start_time
            rows = conn.execute(
                """
                SELECT * FROM class_schedules
                ORDER BY
                    CASE LOWER(day_of_week)
                        WHEN 'monday' THEN 1
                        WHEN 'tuesday' THEN 2
                        WHEN 'wednesday' THEN 3
                        WHEN 'thursday' THEN 4
                        WHEN 'friday' THEN 5
                        WHEN 'saturday' THEN 6
                        WHEN 'sunday' THEN 7
                        ELSE 8
                    END ASC,
                    start_time ASC
                """
            ).fetchall()

    return [dict(row) for row in rows]


def delete_class_schedule(schedule_id: int) -> dict[str, Any]:
    """Delete a class session from the timetable by its numeric ID."""
    with get_connection() as conn:
        cursor = conn.execute("DELETE FROM class_schedules WHERE id = ?", (schedule_id,))
        conn.commit()
        if cursor.rowcount == 0:
            return {"status": "not_found", "id": schedule_id}
    return {"status": "deleted", "id": schedule_id}

def update_class_schedule(
    schedule_id: int,
    course_code: str,
    unit_name: str,
    day_of_week: str,
    start_time: str,
    end_time: str,
    venue_type: str,
    venue_detail: str = "",
    entry_type: str = "Class"
) -> dict[str, Any]:
    """Update an existing class session in the weekly timetable by its numeric ID."""
    clean_code = course_code.strip().upper()
    clean_day = day_of_week.strip().capitalize()
    clean_type = venue_type.strip().capitalize()
    clean_entry_type = "Exam" if entry_type.strip().lower() == "exam" else "Class"

    with get_connection() as conn:
        cursor = conn.execute(
            """
            UPDATE class_schedules
            SET course_code = ?, unit_name = ?, day_of_week = ?, start_time = ?,
                end_time = ?, venue_type = ?, venue_detail = ?, entry_type = ?
            WHERE id = ?
            """,
            (
                clean_code,
                unit_name.strip(),
                clean_day,
                start_time.strip(),
                end_time.strip(),
                clean_type,
                venue_detail.strip(),
                clean_entry_type,
                schedule_id,
            ),
        )
        conn.commit()
        if cursor.rowcount == 0:
            return {"status": "not_found", "id": schedule_id}

    return {
        "status": "updated",
        "id": schedule_id,
        "course_code": clean_code,
        "unit_name": unit_name.strip(),
        "day_of_week": clean_day,
        "start_time": start_time.strip(),
        "end_time": end_time.strip(),
        "venue_type": clean_type,
        "venue_detail": venue_detail.strip(),
        "entry_type": clean_entry_type,
    }


# ==============================================================================
# SECTION C: UNIT PDFs & "WHERE I LEFT OFF" STUDY CHECKPOINTS
# ==============================================================================

def create_unit_pdf_record(
    course_code: str,
    unit_name: str,
    title: str,
    stored_filename: str,
    total_pages: int = 0,
) -> dict[str, Any]:
    """Save metadata for an uploaded unit PDF document in SQLite."""
    now_iso = datetime.now(timezone.utc).isoformat()
    clean_code = course_code.strip().upper()

    with get_connection() as conn:
        cursor = conn.execute(
            """
            INSERT INTO unit_pdfs (
                course_code, unit_name, title, stored_filename,
                last_page, total_pages, last_topic_note, updated_at
            )
            VALUES (?, ?, ?, ?, 1, ?, 'Page 1 • Ready to study', ?)
            """,
            (clean_code, unit_name.strip(), title.strip(), stored_filename, total_pages, now_iso),
        )
        conn.commit()
        new_id = cursor.lastrowid

    return {
        "status": "uploaded",
        "id": new_id,
        "course_code": clean_code,
        "unit_name": unit_name.strip(),
        "title": title.strip(),
        "stored_filename": stored_filename,
        "last_page": 1,
        "total_pages": total_pages,
        "last_topic_note": "Page 1 • Ready to study",
        "updated_at": now_iso,
    }


def get_study_checkpoints(course_code: str = "") -> list[dict[str, Any]]:
    """List all uploaded unit PDFs along with the exact page and topic where the student left off.

    Args:
        course_code: Optional course code filter (e.g., 'CSC 412'). Leave empty for all units.
    """
    with get_connection() as conn:
        if course_code.strip():
            rows = conn.execute(
                """
                SELECT * FROM unit_pdfs
                WHERE UPPER(course_code) = UPPER(?)
                ORDER BY updated_at DESC
                """,
                (course_code.strip(),),
            ).fetchall()
        else:
            rows = conn.execute(
                "SELECT * FROM unit_pdfs ORDER BY course_code ASC, updated_at DESC"
            ).fetchall()

    return [dict(row) for row in rows]


def update_study_progress(
    pdf_id: int,
    last_page: int,
    last_topic_note: str,
) -> dict[str, Any]:
    """Bookmark the exact page number and topic note where the student stopped reading a unit PDF.

    Args:
        pdf_id: Integer ID of the unit PDF record.
        last_page: Page number the student reached (e.g., 42).
        last_topic_note: Summary of where they left off (e.g., 'Stopped at Raft Leader Election').
    """
    now_iso = datetime.now(timezone.utc).isoformat()
    with get_connection() as conn:
        cursor = conn.execute(
            """
            UPDATE unit_pdfs
            SET last_page = ?, last_topic_note = ?, updated_at = ?
            WHERE id = ?
            """,
            (last_page, last_topic_note.strip(), now_iso, pdf_id),
        )
        conn.commit()
        if cursor.rowcount == 0:
            return {"status": "not_found", "id": pdf_id}

    return {
        "status": "updated",
        "id": pdf_id,
        "last_page": last_page,
        "last_topic_note": last_topic_note.strip(),
        "updated_at": now_iso,
    }
# ---------- Courses (with Trash / Restore) ----------

def get_courses(include_deleted: bool = False) -> list[dict]:
    with get_connection() as conn:
        if include_deleted:
            rows = conn.execute(
                """
                SELECT c.*,
                       (SELECT COUNT(*) FROM contacts ct WHERE ct.course_id = c.id) AS contact_count,
                       (SELECT COUNT(*) FROM unit_pdfs p WHERE UPPER(p.course_code) = UPPER(c.course_code)) AS pdf_count
                FROM courses c
                WHERE c.is_deleted = 1
                ORDER BY c.deleted_at DESC, c.course_code ASC
                """
            ).fetchall()
        else:
            rows = conn.execute(
                """
                SELECT c.*,
                       (SELECT COUNT(*) FROM contacts ct WHERE ct.course_id = c.id) AS contact_count,
                       (SELECT COUNT(*) FROM unit_pdfs p WHERE UPPER(p.course_code) = UPPER(c.course_code)) AS pdf_count
                FROM courses c
                WHERE c.is_deleted = 0
                ORDER BY c.course_code ASC
                """
            ).fetchall()
    return [dict(row) for row in rows]


def add_course(course_code: str, unit_name: str) -> dict:
    clean_code = course_code.strip().upper()
    clean_name = unit_name.strip()
    now_iso = datetime.now().isoformat(timespec="seconds")
    with get_connection() as conn:
        cursor = conn.execute(
            """
            INSERT INTO courses (course_code, unit_name, is_deleted, deleted_at, created_at)
            VALUES (?, ?, 0, NULL, ?)
            """,
            (clean_code, clean_name, now_iso),
        )
        new_id = cursor.lastrowid
        row = conn.execute(
            "SELECT * FROM courses WHERE id = ?", (new_id,)
        ).fetchone()
    return dict(row)


def update_course(course_id: int, course_code: str, unit_name: str) -> dict | None:
    clean_code = course_code.strip().upper()
    clean_name = unit_name.strip()
    with get_connection() as conn:
        cursor = conn.execute(
            """
            UPDATE courses
            SET course_code = ?, unit_name = ?
            WHERE id = ?
            """,
            (clean_code, clean_name, course_id),
        )
        if cursor.rowcount == 0:
            return None
        row = conn.execute(
            "SELECT * FROM courses WHERE id = ?", (course_id,)
        ).fetchone()
    return dict(row)


def soft_delete_course(course_id: int) -> bool:
    now_iso = datetime.now().isoformat(timespec="seconds")
    with get_connection() as conn:
        cursor = conn.execute(
            """
            UPDATE courses
            SET is_deleted = 1, deleted_at = ?
            WHERE id = ?
            """,
            (now_iso, course_id),
        )
        return cursor.rowcount > 0


def restore_course(course_id: int) -> bool:
    with get_connection() as conn:
        cursor = conn.execute(
            """
            UPDATE courses
            SET is_deleted = 0, deleted_at = NULL
            WHERE id = ?
            """,
            (course_id,),
        )
        return cursor.rowcount > 0


def permanently_delete_course(course_id: int) -> bool:
    with get_connection() as conn:
        # Move any attached contacts to General (course_id = NULL) before deleting
        conn.execute(
            "UPDATE contacts SET course_id = NULL WHERE course_id = ?",
            (course_id,),
        )
        cursor = conn.execute(
            "DELETE FROM courses WHERE id = ? AND is_deleted = 1",
            (course_id,),
        )
        return cursor.rowcount > 0


# ---------- Contacts (Unit-linked + General Class Rep) ----------

def get_contacts(course_id: int | None = None, general_only: bool = False) -> list[dict]:
    with get_connection() as conn:
        if general_only:
            rows = conn.execute(
                """
                SELECT * FROM contacts
                WHERE course_id IS NULL
                ORDER BY name ASC
                """
            ).fetchall()
        elif course_id is not None:
            rows = conn.execute(
                """
                SELECT * FROM contacts
                WHERE course_id = ?
                ORDER BY role ASC, name ASC
                """,
                (course_id,),
            ).fetchall()
        else:
            rows = conn.execute(
                """
                SELECT * FROM contacts
                ORDER BY (course_id IS NOT NULL) ASC, role ASC, name ASC
                """
            ).fetchall()
    return [dict(row) for row in rows]


def add_contact(
    name: str,
    role: str,
    phone: str,
    course_id: int | None = None,
    email: str = "",
    office_hours: str = "",
) -> dict:
    # General contacts (course_id=None) default to Class Rep
    if course_id is None:
        clean_role = "Class Rep"
    else:
        clean_role = role.strip() if role.strip() in ("Lecturer", "Class Rep") else "Lecturer"

    now_iso = datetime.now().isoformat(timespec="seconds")
    with get_connection() as conn:
        cursor = conn.execute(
            """
            INSERT INTO contacts (
                course_id, name, role, phone, email, office_hours, created_at
            )
            VALUES (?, ?, ?, ?, ?, ?, ?)
            """,
            (
                course_id,
                name.strip(),
                clean_role,
                phone.strip(),
                email.strip(),
                office_hours.strip(),
                now_iso,
            ),
        )
        new_id = cursor.lastrowid
        row = conn.execute(
            "SELECT * FROM contacts WHERE id = ?", (new_id,)
        ).fetchone()
    return dict(row)


def update_contact(
    contact_id: int,
    name: str,
    role: str,
    phone: str,
    course_id: int | None = None,
    email: str = "",
    office_hours: str = "",
) -> dict | None:
    if course_id is None:
        clean_role = "Class Rep"
    else:
        clean_role = role.strip() if role.strip() in ("Lecturer", "Class Rep") else "Lecturer"

    with get_connection() as conn:
        cursor = conn.execute(
            """
            UPDATE contacts
            SET course_id = ?, name = ?, role = ?, phone = ?, email = ?, office_hours = ?
            WHERE id = ?
            """,
            (
                course_id,
                name.strip(),
                clean_role,
                phone.strip(),
                email.strip(),
                office_hours.strip(),
                contact_id,
            ),
        )
        if cursor.rowcount == 0:
            return None
        row = conn.execute(
            "SELECT * FROM contacts WHERE id = ?", (contact_id,)
        ).fetchone()
    return dict(row)


def delete_contact(contact_id: int) -> bool:
    with get_connection() as conn:
        cursor = conn.execute(
            "DELETE FROM contacts WHERE id = ?", (contact_id,)
        )
        return cursor.rowcount > 0