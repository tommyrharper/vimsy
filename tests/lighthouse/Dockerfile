# The player's computer in tests/lighthouse.sh: what a fresh machine brings, and nothing of the game. Its Python
# is as old as a Mac's, 3.9.
FROM python:3.9-slim
RUN apt-get update && apt-get install -y --no-install-recommends ca-certificates curl git openssh-client \
 && rm -rf /var/lib/apt/lists/*
