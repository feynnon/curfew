#!/usr/bin/env python3
"""Puts door.js and the font into one page to try the drafts: door-demo.html."""
import base64, pathlib
here = pathlib.Path(__file__).resolve().parent
font = base64.b64encode((here / "../../docs/design-system/fonts/HostGrotesk.ttf").read_bytes()).decode()
page = (here / "page.html").read_text().replace("__FONT__", font).replace("__DOOR__", (here / "door.js").read_text())
(here / "door-demo.html").write_text(page)
