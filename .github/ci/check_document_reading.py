"""Start the MarkItDown server exactly as .vscode/mcp.json configures it and check that it reads
the document formats the test-case-reviewer relies on (run in CI on macOS and Windows)."""

import asyncio
import json
import os
import sys
import tempfile
from pathlib import Path

from docx import Document
from mcp import ClientSession, StdioServerParameters
from mcp.client.stdio import get_default_environment, stdio_client
from openpyxl import Workbook
from PIL import Image, ImageDraw
from pptx import Presentation
from reportlab.pdfgen import canvas

ROOT = Path(__file__).resolve().parents[2]


def make_documents(folder: Path) -> dict[str, str | None]:
    doc = Document()
    doc.add_heading("BRD-1 Loan v1.0", 0)
    doc.add_paragraph("FR-1: Loan amount 50,000 to 20,00,000.")
    doc.save(folder / "brd.docx")
    wb = Workbook()
    wb.active.append(["ID", "Expected", "Requirement"])
    wb.active.append(["TC-1", "EMI 16,607.15", "FR-3"])
    wb.save(folder / "cases.xlsx")
    pdf = canvas.Canvas(str(folder / "signoff.pdf"))
    pdf.drawString(72, 720, "Signed off on 2026-11-28")
    pdf.save()
    deck = Presentation()
    slide = deck.slides.add_slide(deck.slide_layouts[1])
    slide.shapes.title.text = "Review"
    slide.placeholders[1].text = "FR-4: Admin unlock"
    deck.save(folder / "review.pptx")
    image = Image.new("RGB", (600, 120), "white")
    ImageDraw.Draw(image).text((10, 50), "FR-7 scanned", fill="black")
    image.save(folder / "scanned.pdf")
    # expected text, or None when the converter must return (almost) nothing
    return {"brd.docx": "FR-1", "cases.xlsx": "16,607.15", "signoff.pdf": "Signed off",
            "review.pptx": "FR-4", "scanned.pdf": None}


async def main() -> int:
    server = json.loads((ROOT / ".vscode/mcp.json").read_text(encoding="utf-8"))["servers"]["markitdown"]
    env = {**get_default_environment(), **server.get("env", {}), "PATH": os.environ["PATH"]}
    params = StdioServerParameters(command=server["command"], args=server["args"], env=env)
    failures = 0
    with tempfile.TemporaryDirectory() as tmp:
        folder = Path(tmp)
        expected = make_documents(folder)
        async with stdio_client(params) as (read, write), ClientSession(read, write) as session:
            await session.initialize()
            tools = [t.name for t in (await session.list_tools()).tools]
            print("tools:", tools)
            for name, needle in expected.items():
                result = await session.call_tool("convert_to_markdown", {"uri": (folder / name).as_uri()})
                text = "".join(getattr(c, "text", "") for c in result.content).strip()
                ok = (needle in text) if needle else len(text) < 20
                failures += not ok
                print(f"{'OK  ' if ok else 'FAIL'} {name}: {text[:80]!r}")
    return 1 if failures else 0


sys.exit(asyncio.run(main()))
