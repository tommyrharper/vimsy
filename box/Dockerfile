# Two images: the gate, which faces the web (and the desk, which faces the agent), and the box, where players log in.
FROM python:3.13-alpine AS gate
RUN apk add --no-cache libqrencode-tools
COPY gate.py apps.py desk.py /app/
CMD ["python", "-u", "/app/gate.py"]

FROM python:3.13-alpine AS box
# ssh runs a command with a short PATH, so python and vim go where it looks.
# No program here runs as anyone but who started it: the setuid bits go.
RUN apk add --no-cache openssh bash neovim less \
 && addgroup players \
 && ln -sf /usr/bin/nvim /usr/bin/vim && ln -sf /usr/bin/nvim /usr/bin/vi \
 && ln -s /usr/local/bin/python3 /usr/bin/python3 && ln -s /usr/local/bin/python3 /usr/bin/python \
 && find / -xdev -type f -perm /6000 -exec chmod a-s {} +
COPY sshd_config /etc/ssh/sshd_config
COPY motd /etc/motd
COPY profile.sh /etc/profile.d/lighthouse.sh
COPY skel /etc/skel
COPY world /lighthouse
COPY box.py /app/box.py
RUN mkdir /etc/skel/public && chmod -R a+rX,go-w /etc/skel /lighthouse
CMD ["python", "-u", "/app/box.py"]
