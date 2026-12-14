FROM python:3.12-slim
RUN pip install --no-cache-dir "httpx>=0.27"
WORKDIR /app
COPY bridge.py .
RUN python bridge.py --selftest && mkdir /data && chown 1000:1000 /data
USER 1000:1000
CMD ["python", "-u", "bridge.py"]
