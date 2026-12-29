# Runs one job in Blender:  python3 job.py <desk>   or   blender -b --factory-startup -P job.py -- <desk>
# The desk is a folder with in.json {"do": "look", ...}. The answer goes to out.json: {"value": ...} or {"no": "why not"}.
# lib/blender.mjs starts it. Works with Blender as a Python module (bpy) and with the whole program.
import json
import os
import runpy
import sys
import traceback

HERE = os.path.dirname(os.path.abspath(__file__))


def own(job):
    """A script of the project, with an empty scene and its own words in sys.argv."""
    import bpy
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sys.argv = [job["script"], *job["words"]]
    os.chdir(job["home"])
    sys.path[0] = os.path.dirname(job["script"])
    try:
        runpy.run_path(job["script"], run_name="__main__")
    except SystemExit as end:
        return {"code": 0 if end.code is None else end.code if isinstance(end.code, int) else 1, "said": end.code if isinstance(end.code, str) else ""}
    except BaseException as error:
        rows = traceback.extract_tb(error.__traceback__)
        rows = [r for r in rows if os.path.isfile(r.filename) and os.path.abspath(r.filename).startswith(job["home"])] or rows[-1:]
        return {"code": 1, "said": "\n".join([f"{type(error).__name__}: {error}", *(f"  {os.path.relpath(r.filename, job['home'])}:{r.lineno} {r.line}" for r in rows)])}
    return {"code": 0, "said": ""}


def main():
    desk = sys.argv[-1]
    with open(os.path.join(desk, "in.json"), encoding="utf8") as file:
        job = json.load(file)
    sys.path.insert(0, HERE)
    sys.dont_write_bytecode = True
    answer = {}
    try:
        if job["do"] == "own":
            answer["value"] = own(job)
        else:
            import desk as tools                     # what the jobs share
            try:
                answer["value"] = __import__({"look": "looks", "convert": "looks", "lighten": "lighter", "bake": "baked", "sheet": "drawn", "make": "made", "info": "looks"}[job["do"]]).run(job)
            except tools.No as no:
                answer["no"] = str(no)
    except ImportError as error:
        answer["no"] = f"This Python can not load Blender: {error}"
    except Exception as error:
        traceback.print_exc()
        answer["no"] = f"Blender could not do it: {type(error).__name__}: {str(error).strip().splitlines()[-1] if str(error).strip() else ''}"
    with open(os.path.join(desk, "out.json"), "w", encoding="utf8") as file:
        json.dump(answer, file)


main()
