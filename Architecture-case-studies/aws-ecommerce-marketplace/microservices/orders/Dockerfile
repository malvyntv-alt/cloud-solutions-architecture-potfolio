FROM python:3.12-slim AS base
ENV PYTHONDONTWRITEBYTECODE=1 PYTHONUNBUFFERED=1
WORKDIR /app
COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt && useradd --create-home --uid 10001 orders
COPY delivery.py main.py db.py auth.py start.py ./
EXPOSE 8080
CMD ["python", "start.py"]

FROM base AS tests
RUN pip install --no-cache-dir pytest==9.2.0 httpx2
COPY test_orders.py .
USER orders
CMD ["python", "-m", "pytest", "-p", "no:cacheprovider", "-q"]

FROM base AS runtime
USER orders
