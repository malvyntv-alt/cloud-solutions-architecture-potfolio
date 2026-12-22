import os
import subprocess
import tempfile

import uvicorn

with tempfile.TemporaryDirectory() as directory:
    options = {}
    if os.getenv("INTERNAL_TLS") == "true":
        key = directory + "/key.pem"
        cert = directory + "/cert.pem"
        subprocess.run([
            "openssl", "req", "-x509", "-newkey", "rsa:2048", "-nodes",
            "-keyout", key, "-out", cert, "-days", "365", "-subj", "/CN=payments",
        ], check=True, stderr=subprocess.DEVNULL)
        options = {"ssl_keyfile": key, "ssl_certfile": cert}
    uvicorn.run("main:app", host="0.0.0.0", port=8080, **options)
