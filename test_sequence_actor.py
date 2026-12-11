"""Visual Paradigm integration check; run only against a disposable VP profile.

Usage: python3 test_sequence_actor.py http://127.0.0.1:22026 /absolute/empty/output-directory
Start with an empty, unsaved project. The test will save and reopen its own project.
"""

import json
import re
import sys
from pathlib import Path
from urllib.request import Request, urlopen


def run(url, output):
    output.mkdir(parents=True, exist_ok=True)
    assert not any(output.iterdir()), "Choose an empty output directory"
    diagram = "Native sequence actor"
    actor = "Nhân sự có quyền"
    project = output / "sequence-actor.vpp"

    def call(tool, **args):
        request = Request(
            url.rstrip("/") + "/api/execute",
            json.dumps({"toolName": tool, "arguments": args}).encode(),
            {"Content-Type": "application/json; charset=UTF-8"},
        )
        with urlopen(request, timeout=30) as response:
            reply = json.load(response)
        result = reply.get("result")
        assert isinstance(result, str) and not result.startswith("Error"), (tool, reply)
        return result

    def on_diagram(tool, **args):
        return call(tool, diagramName=diagram, **args)

    def check(stage, actor_x=40):
        geometry = on_diagram("getDiagramGeometry")
        (output / f"{stage}.txt").write_text(geometry)
        actor_shape = re.search(rf"InteractionActor: {re.escape(actor)} (\d+),\d+ (\d+)x", geometry)
        assert actor_shape and int(actor_shape[1]) == actor_x, geometry
        actor_center = actor_x + int(actor_shape[2]) // 2
        assert "Lifeline: Trang " in geometry and "Lifeline: Hệ thống " in geometry, geometry
        elements = on_diagram("getDiagramElements")
        for label, start, end in [
            ("1: Mở trang", actor, "Trang"),
            ("2: Hiện trang", "Trang", actor),
            ("3: Kiểm tra", "Trang", "Trang"),
        ]:
            assert f"Message '{label}': {start} -> {end}" in elements, elements
        frame = re.search(r"^\s*CombinedFragment: \S+ (-?\d+),(-?\d+) (\d+)x(\d+)", geometry, re.M)
        assert frame, geometry
        left, top, width, height = map(int, frame.groups())
        for label in ["Mở trang", "Hiện trang", "Kiểm tra"]:
            line = next(line for line in geometry.splitlines() if f"Message '{label}'" in line)
            points = [(int(x), int(y)) for x, y in re.findall(r"\((\d+),(\d+)\)", line)]
            assert len(points) >= 2 and all(x > 0 for x, _ in points), line
            x1, y1 = points[0]
            x2, y2 = points[-1]
            if label == "Mở trang":
                assert left < x1 < x2 < left + width and top < y1 == y2 < top + height, line
                assert abs(x1 - actor_center) <= 5, line
            elif label == "Hiện trang":
                assert left < x2 < x1 < left + width and top < y1 == y2 < top + height, line
                assert abs(x2 - actor_center) <= 5, line
            else:
                assert top + height < y1 < y2, line
        report = on_diagram("generateSequenceReport")
        assert f"covering: {actor}, Trang" in report, report
        assert f"{actor} -> Trang: Mở trang" in report, report
        assert f"Trang -> {actor}: Hiện trang" in report, report
        png = output / f"{stage}.png"
        on_diagram("exportDiagramImage", filePath=str(png))
        assert png.read_bytes().startswith(b"\x89PNG\r\n\x1a\n"), png

    info = json.loads(call("getProjectInfo"))
    assert not info["diagramCount"] and not info["file"], (
        "Open an empty, unsaved project in a disposable VP instance"
    )
    call("createSequenceDiagram", diagramName=diagram)
    for name, classifier, kind in [(actor, actor, "actor"), ("Trang", "Trang", "boundary"), ("Hệ thống", "Hệ thống", "participant")]:
        assert on_diagram("addLifeline", lifelineName=name, className=classifier, lifelineType=kind, alias="").startswith("Added lifeline")
    for seq, start, end, label in [("1", actor, "Trang", "Mở trang"), ("2", "Trang", actor, "Hiện trang"), ("3", "Trang", "Trang", "Kiểm tra")]:
        args = dict(fromLifeline=start, toLifeline=end, messageName=label, sequenceNumber=seq)
        if seq == "2":
            assert on_diagram("addReturnMessage", **args).startswith("Added return message")
        else:
            assert on_diagram("addMessage", messageType="sync", **args).startswith("Added message")
    on_diagram("addCombinedFragment", operator="loop", guard="Đến khi xong", coveredLifelines=f"{actor},Trang", fromSeq=1, toSeq=2, operandStarts="")
    check("created")
    assert call("saveProjectAs", filePath=str(project)).startswith("Saved project")
    call("newProject")
    assert json.loads(call("getProjectInfo"))["diagramCount"] == 0
    call("openProject", filePath=str(project))
    assert json.loads(call("getProjectInfo"))["file"] == str(project)
    check("reopened")
    assert (output / "created.png").read_bytes() == (output / "reopened.png").read_bytes()
    on_diagram("setElementBounds", elementName=actor, x=30, y=30, width=136, height=260)
    on_diagram("rerouteConnectors")
    check("moved", actor_x=30)
    reused = "Reuse actor classifier"
    call("createSequenceDiagram", diagramName=reused)
    result = call("addLifeline", diagramName=reused, lifelineName="Giám thị", className=actor,
                  lifelineType="actor", alias="GT")
    assert f"existing actor '{actor}', unchanged" in result, result
    call("addLifeline", diagramName=reused, lifelineName="Trang", className="Trang",
         lifelineType="boundary", alias="")
    for number, handle in [("1", "Giám thị"), ("2", "GT"), ("3", actor)]:
        assert call("addMessage", diagramName=reused, fromLifeline=handle, toLifeline="Trang",
                    messageName="Mở", sequenceNumber=number, messageType="sync").startswith("Added message")
    print("Native Actor, messages and loop checked after creation, reopen and move; classifier reuse verified")


if __name__ == "__main__":
    run(sys.argv[1], Path(sys.argv[2]).resolve())
