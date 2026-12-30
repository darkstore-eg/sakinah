FROM python:3.12-slim
WORKDIR /app
COPY search.py build_index.py app.py ./
ENV SAKINA_INDEX=/data/index.db PORT=8080
EXPOSE 8080
HEALTHCHECK --interval=30s --timeout=5s CMD python3 -c "import urllib.request;urllib.request.urlopen('http://127.0.0.1:8080/health')"
CMD ["python3", "app.py"]
