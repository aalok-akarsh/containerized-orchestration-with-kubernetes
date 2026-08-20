"""
API Gateway - FastAPI Application
Routes requests to microservices
"""

import os
import logging
import httpx
from datetime import datetime
from typing import Optional
from fastapi import FastAPI, HTTPException
from fastapi.responses import JSONResponse
from fastapi.middleware.cors import CORSMiddleware
from fastapi.middleware.trustedhost import TrustedHostMiddleware
from dotenv import load_dotenv

# Load environment variables
load_dotenv()

# Logging configuration
logging.basicConfig(level=logging.INFO)
logger = logging.getLogger(__name__)

# Service URLs - with validation
USER_SERVICE_URL = os.getenv("USER_SERVICE_URL", "http://localhost:8001")
TASK_SERVICE_URL = os.getenv("TASK_SERVICE_URL", "http://localhost:8002")

if not USER_SERVICE_URL or not TASK_SERVICE_URL:
    logger.error("ERROR: USER_SERVICE_URL and TASK_SERVICE_URL must be set")
    raise ValueError("Required environment variables missing: USER_SERVICE_URL, TASK_SERVICE_URL")

# FastAPI App
app = FastAPI(title="API Gateway", version="1.0.0")

# Security Middleware
app.add_middleware(
    TrustedHostMiddleware,
    allowed_hosts=["localhost", "127.0.0.1", "*.example.com"]
)

# CORS Configuration
app.add_middleware(
    CORSMiddleware,
    allow_origins=os.getenv("CORS_ORIGINS", "http://localhost:3000").split(","),
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)

# Security Headers
@app.middleware("http")
async def add_security_headers(request, call_next):
    response = await call_next(request)
    response.headers["X-Content-Type-Options"] = "nosniff"
    response.headers["X-Frame-Options"] = "DENY"
    response.headers["X-XSS-Protection"] = "1; mode=block"
    response.headers["Strict-Transport-Security"] = "max-age=31536000; includeSubDomains"
    return response

# Health check
@app.get("/api/health")
async def health_check():
    """API Gateway health check"""
    return {
        "status": "healthy",
        "service": "api-gateway",
        "timestamp": datetime.utcnow().isoformat()
    }

# Status endpoint
@app.get("/api/status")
async def status():
    """Check status of all microservices"""
    services = {}
    
    # Check User Service
    try:
        async with httpx.AsyncClient() as client:
            response = await client.get(f"{USER_SERVICE_URL}/health", timeout=5)
            services["user_service"] = response.json() if response.status_code == 200 else {"status": "unhealthy"}
    except Exception as e:
        logger.error(f"Error checking user-service: {str(e)}")
        services["user_service"] = {"status": "unreachable", "error": str(e)}
    
    # Check Task Service
    try:
        async with httpx.AsyncClient() as client:
            response = await client.get(f"{TASK_SERVICE_URL}/health", timeout=5)
            services["task_service"] = response.json() if response.status_code == 200 else {"status": "unhealthy"}
    except Exception as e:
        logger.error(f"Error checking task-service: {str(e)}")
        services["task_service"] = {"status": "unreachable", "error": str(e)}
    
    return {
        "gateway_status": "healthy",
        "timestamp": datetime.utcnow().isoformat(),
        "services": services
    }

# User Service Routes
@app.get("/api/users")
async def get_users(skip: int = 0, limit: int = 10):
    """Get all users"""
    try:
        async with httpx.AsyncClient() as client:
            response = await client.get(
                f"{USER_SERVICE_URL}/api/users",
                params={"skip": skip, "limit": limit},
                timeout=5
            )
            response.raise_for_status()
            return response.json()
    except httpx.HTTPError as e:
        logger.error(f"Error calling user-service: {str(e)}")
        raise HTTPException(status_code=response.status_code, detail=str(e))
    except Exception as e:
        logger.error(f"Error: {str(e)}")
        raise HTTPException(status_code=503, detail="User Service unavailable")

@app.post("/api/users")
async def create_user(request_body: dict):
    """Create a new user"""
    try:
        async with httpx.AsyncClient() as client:
            response = await client.post(
                f"{USER_SERVICE_URL}/api/users",
                json=request_body,
                timeout=5
            )
            response.raise_for_status()
            return response.json()
    except httpx.HTTPError as e:
        logger.error(f"Error calling user-service: {str(e)}")
        raise HTTPException(status_code=response.status_code, detail=str(e))
    except Exception as e:
        logger.error(f"Error: {str(e)}")
        raise HTTPException(status_code=503, detail="User Service unavailable")

@app.get("/api/users/{user_id}")
async def get_user(user_id: int):
    """Get a specific user"""
    try:
        async with httpx.AsyncClient() as client:
            response = await client.get(f"{USER_SERVICE_URL}/api/users/{user_id}", timeout=5)
            response.raise_for_status()
            return response.json()
    except httpx.HTTPStatusError as e:
        if e.response.status_code == 404:
            raise HTTPException(status_code=404, detail="User not found")
        logger.error(f"Error calling user-service: {str(e)}")
        raise HTTPException(status_code=e.response.status_code, detail=str(e))
    except Exception as e:
        logger.error(f"Error: {str(e)}")
        raise HTTPException(status_code=503, detail="User Service unavailable")

@app.put("/api/users/{user_id}")
async def update_user(user_id: int, request_body: dict):
    """Update a user"""
    try:
        async with httpx.AsyncClient() as client:
            response = await client.put(
                f"{USER_SERVICE_URL}/api/users/{user_id}",
                json=request_body,
                timeout=5
            )
            response.raise_for_status()
            return response.json()
    except httpx.HTTPStatusError as e:
        logger.error(f"Error calling user-service: {str(e)}")
        raise HTTPException(status_code=e.response.status_code, detail=str(e))
    except Exception as e:
        logger.error(f"Error: {str(e)}")
        raise HTTPException(status_code=503, detail="User Service unavailable")

@app.delete("/api/users/{user_id}")
async def delete_user(user_id: int):
    """Delete a user"""
    try:
        async with httpx.AsyncClient() as client:
            response = await client.delete(f"{USER_SERVICE_URL}/api/users/{user_id}", timeout=5)
            response.raise_for_status()
            return {"status": "deleted"}
    except httpx.HTTPStatusError as e:
        logger.error(f"Error calling user-service: {str(e)}")
        raise HTTPException(status_code=e.response.status_code, detail=str(e))
    except Exception as e:
        logger.error(f"Error: {str(e)}")
        raise HTTPException(status_code=503, detail="User Service unavailable")

# Task Service Routes
@app.get("/api/tasks")
async def get_tasks(skip: int = 0, limit: int = 10):
    """Get all tasks"""
    try:
        async with httpx.AsyncClient() as client:
            response = await client.get(
                f"{TASK_SERVICE_URL}/api/tasks",
                params={"skip": skip, "limit": limit},
                timeout=5
            )
            response.raise_for_status()
            return response.json()
    except Exception as e:
        logger.error(f"Error: {str(e)}")
        raise HTTPException(status_code=503, detail="Task Service unavailable")

@app.post("/api/tasks")
async def create_task(request_body: dict):
    """Create a new task"""
    try:
        async with httpx.AsyncClient() as client:
            response = await client.post(
                f"{TASK_SERVICE_URL}/api/tasks",
                json=request_body,
                timeout=5
            )
            response.raise_for_status()
            return response.json()
    except Exception as e:
        logger.error(f"Error: {str(e)}")
        raise HTTPException(status_code=503, detail="Task Service unavailable")

@app.get("/api/tasks/{task_id}")
async def get_task(task_id: int):
    """Get a specific task"""
    try:
        async with httpx.AsyncClient() as client:
            response = await client.get(f"{TASK_SERVICE_URL}/api/tasks/{task_id}", timeout=5)
            response.raise_for_status()
            return response.json()
    except httpx.HTTPStatusError as e:
        if e.response.status_code == 404:
            raise HTTPException(status_code=404, detail="Task not found")
        raise HTTPException(status_code=e.response.status_code, detail=str(e))
    except Exception as e:
        logger.error(f"Error: {str(e)}")
        raise HTTPException(status_code=503, detail="Task Service unavailable")

@app.put("/api/tasks/{task_id}")
async def update_task(task_id: int, request_body: dict):
    """Update a task"""
    try:
        async with httpx.AsyncClient() as client:
            response = await client.put(
                f"{TASK_SERVICE_URL}/api/tasks/{task_id}",
                json=request_body,
                timeout=5
            )
            response.raise_for_status()
            return response.json()
    except Exception as e:
        logger.error(f"Error: {str(e)}")
        raise HTTPException(status_code=503, detail="Task Service unavailable")

@app.delete("/api/tasks/{task_id}")
async def delete_task(task_id: int):
    """Delete a task"""
    try:
        async with httpx.AsyncClient() as client:
            response = await client.delete(f"{TASK_SERVICE_URL}/api/tasks/{task_id}", timeout=5)
            response.raise_for_status()
            return {"status": "deleted"}
    except Exception as e:
        logger.error(f"Error: {str(e)}")
        raise HTTPException(status_code=503, detail="Task Service unavailable")

@app.get("/api/tasks/user/{user_id}")
async def get_user_tasks(user_id: int, skip: int = 0, limit: int = 10):
    """Get tasks for a specific user"""
    try:
        async with httpx.AsyncClient() as client:
            response = await client.get(
                f"{TASK_SERVICE_URL}/api/tasks/user/{user_id}",
                params={"skip": skip, "limit": limit},
                timeout=5
            )
            response.raise_for_status()
            return response.json()
    except Exception as e:
        logger.error(f"Error: {str(e)}")
        raise HTTPException(status_code=503, detail="Task Service unavailable")

if __name__ == "__main__":
    import uvicorn
    port = int(os.getenv("API_GATEWAY_PORT", 8000))
    workers = int(os.getenv("API_GATEWAY_WORKERS", 4))
    uvicorn.run("app:app", host="0.0.0.0", port=port, workers=workers, log_level="info")
