# Language: Python 3
# Framework / Libraries: FastAPI, Pydantic, Google GenAI SDK (google-genai), python-dotenv, pathlib
# File: Backend/Main.py
# Purpose: Exposes REST endpoints for Assignments, Class Schedules, Unit PDFs + Study Checkpoints,
#          and runs the Gemini 3.5 Flash-Lite tool-calling assistant.

import os
import shutil
import uuid
from contextlib import asynccontextmanager
from datetime import datetime
from pathlib import Path
from typing import Any

from dotenv import load_dotenv
from fastapi import FastAPI, File, Form, HTTPException, UploadFile
from fastapi.middleware.cors import CORSMiddleware
from fastapi.staticfiles import StaticFiles
from google import genai
from google.genai import types
from pydantic import BaseModel, Field

from database import (
    add_assignment,
    add_class_schedule,
    create_unit_pdf_record,
    delete_class_schedule,
    delete_assignment,
    get_study_checkpoints,
    get_upcoming_assignments,
    get_weekly_schedule,
    init_db,
    mark_assignment_completed,
    update_assignment,
    update_study_progress,
    update_class_schedule,
)
from database import (
    get_courses,
    add_course,
    update_course,
    soft_delete_course,
    restore_course,
    permanently_delete_course,
    get_contacts,
    add_contact,
    update_contact,
    delete_contact,
)
# Resolve paths relative to Backend/Main.py
BASE_DIR = Path(__file__).resolve().parent
UPLOAD_DIR = BASE_DIR / "uploaded_pdfs"
UPLOAD_DIR.mkdir(parents=True, exist_ok=True)

load_dotenv(dotenv_path=BASE_DIR / ".env")


@asynccontextmanager
async def lifespan(app: FastAPI):
    """Initialize SQLite tables and PDF storage directory on server startup."""
    UPLOAD_DIR.mkdir(parents=True, exist_ok=True)
    init_db()
    yield


app = FastAPI(
    title="Campus Assignment, Schedule & Study Hub API (P01)",
    version="2.0.0",
    lifespan=lifespan,
)

# Enable CORS so Chrome (Flutter Web) and Android devices can communicate with this backend
app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)

# Serve uploaded unit PDFs directly so Chrome or Android PDF viewers can open them via URL
app.mount("/pdfs/files", StaticFiles(directory=str(UPLOAD_DIR)), name="uploaded_pdfs")

MODEL_ID = "gemini-3.5-flash-lite"

# All Python functions callable by the Gemini AI Study Assistant
TOOL_REGISTRY = {
    "add_assignment": add_assignment,
    "get_upcoming_assignments": get_upcoming_assignments,
    "mark_assignment_completed": mark_assignment_completed,
    "add_class_schedule": add_class_schedule,
    "get_weekly_schedule": get_weekly_schedule,
    "get_study_checkpoints": get_study_checkpoints,
    "update_study_progress": update_study_progress,
}

# Tools that write to SQLite and signal Flutter to refresh its UI and local notifications
MUTATING_TOOLS = {
    "add_assignment",
    "mark_assignment_completed",
    "add_class_schedule",
    "update_study_progress",
}


def get_gemini_client() -> genai.Client:
    """Validate GEMINI_API_KEY at request time instead of crashing Uvicorn on startup."""
    load_dotenv(dotenv_path=BASE_DIR / ".env", override=True)
    api_key = os.getenv("GEMINI_API_KEY", "").strip()

    if not api_key or api_key == "your_actual_gemini_api_key_here":
        raise HTTPException(
            status_code=500,
            detail="GEMINI_API_KEY is missing or still set to placeholder inside Backend/.env",
        )
    return genai.Client(api_key=api_key)


# ==============================================================================
# PYDANTIC REQUEST / RESPONSE SCHEMAS
# ==============================================================================

class AssignmentCreate(BaseModel):
    course_code: str = Field(..., example="CSC 412")
    title: str = Field(..., example="Distributed Systems Lab 2")
    due_date: str = Field(..., example="2026-12-15T17:00:00")
    notes: str = Field(default="", example="Push code to GitHub and submit PDF report")


class ScheduleCreate(BaseModel):
    course_code: str = Field(..., example="CSC 412")
    unit_name: str = Field(..., example="Distributed Systems")
    day_of_week: str = Field(..., example="Monday")
    start_time: str = Field(..., example="10:00")
    end_time: str = Field(..., example="12:00")
    venue_type: str = Field(..., example="Lab")  # "Lab", "Physical", or "Online"
    venue_detail: str = Field(default="", example="ICT Lab 2")
    entry_type: str = Field(default="Class", example="Class")

class StudyProgressUpdate(BaseModel):
    last_page: int = Field(..., ge=1, example=42)
    last_topic_note: str = Field(..., example="Stopped at Raft Consensus Algorithm")


class ChatRequest(BaseModel):
    message: str = Field(..., example="I stopped on page 42 of CSC 412. Remind me to continue tomorrow at 7 PM.")


class ChatResponse(BaseModel):
    reply: str
    sync_required: bool
    tools_called: list[str]
class CourseCreate(BaseModel):
    course_code: str
    unit_name: str


class CourseUpdate(BaseModel):
    course_code: str
    unit_name: str


class ContactCreate(BaseModel):
    name: str
    role: str = "Lecturer"
    phone: str
    course_id: int | None = None
    email: str = ""
    office_hours: str = ""


class ContactUpdate(BaseModel):
    name: str
    role: str = "Lecturer"
    phone: str
    course_id: int | None = None
    email: str = ""
    office_hours: str = ""

# ==============================================================================
# HEALTH & ASSIGNMENTS ENDPOINTS
# ==============================================================================

@app.get("/health")
def health_check() -> dict[str, str]:
    return {"status": "ok"}


@app.get("/assignments")
def list_assignments(include_completed: bool = False) -> dict[str, Any]:
    items = get_upcoming_assignments(include_completed=include_completed)
    return {"count": len(items), "assignments": items}


@app.post("/assignments", status_code=201)
def create_assignment(payload: AssignmentCreate) -> dict[str, Any]:
    created = add_assignment(
        course_code=payload.course_code,
        title=payload.title,
        due_date=payload.due_date,
        notes=payload.notes,
    )
    return {"assignment": created, "sync_required": True}


@app.patch("/assignments/{assignment_id}/complete")
def complete_assignment(assignment_id: int) -> dict[str, Any]:
    result = mark_assignment_completed(assignment_id)
    if result["status"] == "not_found":
        raise HTTPException(status_code=404, detail=f"Assignment {assignment_id} not found")
    return {"result": result, "sync_required": True}

@app.put("/assignments/{assignment_id}")
def edit_assignment(assignment_id: int, payload: AssignmentCreate):
    result = update_assignment(
        assignment_id=assignment_id,
        course_code=payload.course_code,
        title=payload.title,
        due_date=payload.due_date,
        notes=payload.notes or "",
    )
    if result["status"] == "not_found":
        raise HTTPException(status_code=404, detail="Assignment not found")
    return result


@app.delete("/assignments/{assignment_id}")
def remove_assignment(assignment_id: int):
    result = delete_assignment(assignment_id)
    if result["status"] == "not_found":
        raise HTTPException(status_code=404, detail="Assignment not found")
    return result
# ==============================================================================
# CLASS SCHEDULE ENDPOINTS (LECTURES, LABS, AND ONLINE SESSIONS)
# ==============================================================================

@app.get("/schedules")
def list_schedules(day_of_week: str = "") -> dict[str, Any]:
    items = get_weekly_schedule(day_of_week=day_of_week)
    return {"count": len(items), "schedules": items}


@app.post("/schedules", status_code=201)
def create_schedule(payload: ScheduleCreate) -> dict[str, Any]:
    created = add_class_schedule(
        course_code=payload.course_code,
        unit_name=payload.unit_name,
        day_of_week=payload.day_of_week,
        start_time=payload.start_time,
        end_time=payload.end_time,
        venue_type=payload.venue_type,
        venue_detail=payload.venue_detail,
        entry_type=payload.entry_type,
    )
    return {"schedule": created, "sync_required": True}

@app.put("/schedules/{schedule_id}")
def edit_schedule(schedule_id: int, payload: ScheduleCreate) -> dict[str, Any]:
    result = update_class_schedule(
        schedule_id=schedule_id,
        course_code=payload.course_code,
        unit_name=payload.unit_name,
        day_of_week=payload.day_of_week,
        start_time=payload.start_time,
        end_time=payload.end_time,
        venue_type=payload.venue_type,
        venue_detail=payload.venue_detail,
        entry_type=payload.entry_type,
    )
    if result["status"] == "not_found":
        raise HTTPException(status_code=404, detail=f"Schedule {schedule_id} not found")
    return {"result": result, "sync_required": True}
    
@app.delete("/schedules/{schedule_id}")
def remove_schedule(schedule_id: int) -> dict[str, Any]:
    result = delete_class_schedule(schedule_id)
    if result["status"] == "not_found":
        raise HTTPException(status_code=404, detail=f"Schedule {schedule_id} not found")
    return {"result": result, "sync_required": True}


# ==============================================================================
# UNIT PDFs & "WHERE I LEFT OFF" STUDY CHECKPOINT ENDPOINTS
# ==============================================================================

@app.get("/pdfs")
def list_unit_pdfs(course_code: str = "") -> dict[str, Any]:
    records = get_study_checkpoints(course_code=course_code)
    # Attach a direct static file URL so Flutter can open the PDF in one tap
    for rec in records:
        rec["file_url"] = f"/pdfs/files/{rec['stored_filename']}"
    return {"count": len(records), "pdfs": records}


@app.post("/pdfs/upload", status_code=201)
async def upload_unit_pdf(
    course_code: str = Form(...),
    unit_name: str = Form(...),
    title: str = Form(...),
    total_pages: int = Form(0),
    file: UploadFile = File(...),
) -> dict[str, Any]:
    """Upload a unit PDF file, save it to uploaded_pdfs/, and initialize its study checkpoint."""
    if not file.filename or not file.filename.lower().endswith(".pdf"):
        raise HTTPException(status_code=400, detail="Only .pdf files are supported")

    # Generate a unique filename so two units uploading 'lecture1.pdf' never overwrite each other
    safe_stem = "".join(c if c.isalnum() else "_" for c in Path(file.filename).stem)[:40]
    unique_filename = f"{course_code.strip().upper().replace(' ', '_')}_{safe_stem}_{uuid.uuid4().hex[:8]}.pdf"
    destination = UPLOAD_DIR / unique_filename

    with destination.open("wb") as buffer:
        shutil.copyfileobj(file.file, buffer)

    record = create_unit_pdf_record(
        course_code=course_code,
        unit_name=unit_name,
        title=title,
        stored_filename=unique_filename,
        total_pages=total_pages,
    )
    record["file_url"] = f"/pdfs/files/{unique_filename}"
    return {"pdf": record, "sync_required": True}


@app.patch("/pdfs/{pdf_id}/progress")
def save_pdf_study_progress(pdf_id: int, payload: StudyProgressUpdate) -> dict[str, Any]:
    """Update the exact page number and topic note where the student stopped studying."""
    result = update_study_progress(
        pdf_id=pdf_id,
        last_page=payload.last_page,
        last_topic_note=payload.last_topic_note,
    )
    if result["status"] == "not_found":
        raise HTTPException(status_code=404, detail=f"PDF record {pdf_id} not found")
    return {"result": result, "sync_required": True}


# ==============================================================================
# AI STUDY ASSISTANT ENDPOINT (GEMINI FUNCTION CALLING)
# ==============================================================================

@app.post("/chat", response_model=ChatResponse)
def chat_with_assistant(payload: ChatRequest) -> ChatResponse:
    """Process natural-language requests for tasks, class schedules, and PDF study checkpoints."""
    client = get_gemini_client()
    current_time_str = datetime.now().astimezone().strftime("%A, %Y-%m-%d %H:%M:%S %Z")

    system_instruction = (
        "You are a concise, practical university AI Study Assistant built into a Campus Assignment, "
        "Timetable, and Study Checkpoint app. You can:\n"
        "1. Add, view, and complete assignments or study reminders (add_assignment, get_upcoming_assignments, mark_assignment_completed).\n"
        "2. Add and check weekly lectures, labs, and online classes (add_class_schedule, get_weekly_schedule).\n"
        "3. Check and update where the student left off in their unit PDFs (get_study_checkpoints, update_study_progress).\n"
        f"Current local date and time: {current_time_str}.\n"
        "Always convert relative dates ('tomorrow at 7 PM', 'next Monday') into exact ISO 8601 format "
        "(YYYY-MM-DDTHH:MM:SS) using the current date/time above. "
        "If a student says they stopped on a certain page/topic of a unit PDF and wants a reminder to resume, "
        "call get_study_checkpoints to find the PDF ID, call update_study_progress to save where they left off, "
        "and call add_assignment to schedule their study reminder with the page and topic in the notes."
    )

    config = types.GenerateContentConfig(
        system_instruction=system_instruction,
        tools=[
            add_assignment,
            get_upcoming_assignments,
            mark_assignment_completed,
            add_class_schedule,
            get_weekly_schedule,
            get_study_checkpoints,
            update_study_progress,
        ],
        automatic_function_calling=types.AutomaticFunctionCallingConfig(disable=True),
        temperature=0.3,
    )

    contents: list[types.Content] = [
        types.Content(role="user", parts=[types.Part.from_text(text=payload.message)])
    ]

    tools_called: list[str] = []
    sync_required = False

    try:
        for _ in range(6):
            response = client.models.generate_content(
                model=MODEL_ID,
                contents=contents,
                config=config,
            )

            candidate_content = response.candidates[0].content
            contents.append(candidate_content)

            function_calls = [
                part.function_call for part in candidate_content.parts if part.function_call
            ]

            if not function_calls:
                return ChatResponse(
                    reply=response.text or "Done.",
                    sync_required=sync_required,
                    tools_called=tools_called,
                )

            response_parts: list[types.Part] = []
            for fc in function_calls:
                fn_name = fc.name
                fn_args = dict(fc.args) if fc.args else {}
                tools_called.append(fn_name)

                if fn_name in MUTATING_TOOLS:
                    sync_required = True

                fn = TOOL_REGISTRY.get(fn_name)
                if fn is None:
                    tool_output: Any = {"error": f"Unknown tool: {fn_name}"}
                else:
                    try:
                        tool_output = fn(**fn_args)
                    except Exception as exc:
                        tool_output = {"error": str(exc)}

                response_parts.append(
                    types.Part.from_function_response(
                        name=fn_name,
                        response={"result": tool_output},
                    )
                )

            contents.append(types.Content(role="user", parts=response_parts))

    except Exception as api_err:
        print(f"[GEMINI ERROR] {api_err}")
        raise HTTPException(status_code=502, detail=f"Gemini API error: {str(api_err)}")

    raise HTTPException(status_code=500, detail="Exceeded maximum tool-calling iterations")
# ---------- Courses & Trash Endpoints ----------

@app.get("/courses")
def list_courses(include_deleted: bool = False):
    return get_courses(include_deleted=include_deleted)


@app.post("/courses")
def create_course(payload: CourseCreate):
    try:
        return add_course(
            course_code=payload.course_code,
            unit_name=payload.unit_name,
        )
    except Exception as e:
        if "UNIQUE constraint failed" in str(e):
            raise HTTPException(
                status_code=409,
                detail="A course with that code already exists.",
            )
        raise HTTPException(status_code=400, detail=str(e))


@app.put("/courses/{course_id}")
def edit_course(course_id: int, payload: CourseUpdate):
    try:
        updated = update_course(
            course_id=course_id,
            course_code=payload.course_code,
            unit_name=payload.unit_name,
        )
        if not updated:
            raise HTTPException(status_code=404, detail="Course not found")
        return updated
    except HTTPException:
        raise
    except Exception as e:
        if "UNIQUE constraint failed" in str(e):
            raise HTTPException(
                status_code=409,
                detail="A course with that code already exists.",
            )
        raise HTTPException(status_code=400, detail=str(e))


@app.delete("/courses/{course_id}")
def trash_course(course_id: int):
    if not soft_delete_course(course_id):
        raise HTTPException(status_code=404, detail="Course not found")
    return {"status": "moved_to_trash", "id": course_id}


@app.post("/courses/{course_id}/restore")
def restore_trashed_course(course_id: int):
    if not restore_course(course_id):
        raise HTTPException(status_code=404, detail="Course not found")
    return {"status": "restored", "id": course_id}


@app.delete("/courses/{course_id}/permanent")
def hard_delete_course(course_id: int):
    if not permanently_delete_course(course_id):
        raise HTTPException(
            status_code=404,
            detail="Course not found in Trash",
        )
    return {"status": "permanently_deleted", "id": course_id}


# ---------- Contacts Endpoints ----------

@app.get("/contacts")
def list_contacts(course_id: int | None = None, general_only: bool = False):
    return get_contacts(course_id=course_id, general_only=general_only)


@app.post("/contacts")
def create_contact(payload: ContactCreate):
    return add_contact(
        name=payload.name,
        role=payload.role,
        phone=payload.phone,
        course_id=payload.course_id,
        email=payload.email,
        office_hours=payload.office_hours,
    )


@app.put("/contacts/{contact_id}")
def edit_contact(contact_id: int, payload: ContactUpdate):
    updated = update_contact(
        contact_id=contact_id,
        name=payload.name,
        role=payload.role,
        phone=payload.phone,
        course_id=payload.course_id,
        email=payload.email,
        office_hours=payload.office_hours,
    )
    if not updated:
        raise HTTPException(status_code=404, detail="Contact not found")
    return updated


@app.delete("/contacts/{contact_id}")
def remove_contact(contact_id: int):
    if not delete_contact(contact_id):
        raise HTTPException(status_code=404, detail="Contact not found")
    return {"status": "deleted", "id": contact_id}