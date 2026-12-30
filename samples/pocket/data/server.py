# Hello, server. Each note says what a line does. The line itself comes after #>
# Type it under its note, or put the cursor on the # and press 3x: the line wakes up.
# Mind the spaces at the front: to Python they mean "this belongs to the line above".

# Python has a web server inside. Fetch its two parts, and the one that writes JSON:
#> from http.server import BaseHTTPRequestHandler, HTTPServer
#> import json

# What to say at each address: a dict, with the path first and then the answer.
# json.dumps turns a dict into JSON: plain text that any app can read.
#> PAGES = {"/": "Hello from Pocket Island\n", "/days": json.dumps({"days": 42})}

# A class is a bundle of functions. This one is a web server's manners, plus one of ours:
#> class Island(BaseHTTPRequestHandler):

# do_GET runs each time somebody asks for a page. self.path is what they asked for.
#>     def do_GET(self):

# First the status code: 200 for "here you are", 404 for "no such page". Then a blank line.
#>         self.send_response(200 if self.path in PAGES else 404)
#>         self.end_headers()

# Then the words. encode() turns text into bytes, and bytes are what travels.
#>         self.wfile.write(PAGES.get(self.path, "No such page\n").encode())

# Open the door: this computer only, port 8000. Then serve for ever.
#> HTTPServer(("127.0.0.1", 8000), Island).serve_forever()
