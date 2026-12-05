FROM python:3.12-slim
WORKDIR /app
#installs psycopg2 and other dependencies
COPY requirements.txt . 
RUN pip install --no-cache-dir -r requirements.txt
COPY app.py .
USER 10001:10001
EXPOSE 8080
CMD ["python", "-u", "app.py"]
