"""
Unit tests for User Service
"""

import pytest
from fastapi.testclient import TestClient
from sqlalchemy import create_engine
from sqlalchemy.orm import sessionmaker

from app import app, Base, get_db, UserDB

# Use in-memory SQLite database for testing
SQLALCHEMY_DATABASE_URL = "sqlite:///./test.db"

engine = create_engine(
    SQLALCHEMY_DATABASE_URL, connect_args={"check_same_thread": False}
)
TestingSessionLocal = sessionmaker(autocommit=False, autoflush=False, bind=engine)

Base.metadata.create_all(bind=engine)

def override_get_db():
    try:
        db = TestingSessionLocal()
        yield db
    finally:
        db.close()

app.dependency_overrides[get_db] = override_get_db

client = TestClient(app)

@pytest.fixture(autouse=True)
def cleanup():
    """Clean up before each test"""
    Base.metadata.drop_all(bind=engine)
    Base.metadata.create_all(bind=engine)
    yield
    Base.metadata.drop_all(bind=engine)

def test_health_check():
    """Test health check endpoint"""
    response = client.get("/health")
    assert response.status_code == 200
    assert response.json()["status"] == "healthy"
    assert response.json()["service"] == "user-service"

def test_create_user():
    """Test creating a new user"""
    user_data = {
        "email": "test@example.com",
        "name": "Test User"
    }
    response = client.post("/api/users", json=user_data)
    assert response.status_code == 201
    assert response.json()["email"] == "test@example.com"
    assert response.json()["name"] == "Test User"

def test_create_duplicate_email():
    """Test that duplicate emails are rejected"""
    user_data = {"email": "test@example.com", "name": "Test User"}
    
    # Create first user
    response1 = client.post("/api/users", json=user_data)
    assert response1.status_code == 201
    
    # Try to create duplicate
    response2 = client.post("/api/users", json=user_data)
    assert response2.status_code == 400

def test_get_users():
    """Test retrieving users"""
    # Create a user
    user_data = {"email": "test@example.com", "name": "Test User"}
    client.post("/api/users", json=user_data)
    
    # Get users
    response = client.get("/api/users")
    assert response.status_code == 200
    assert len(response.json()) == 1

def test_get_user_by_id():
    """Test retrieving a specific user"""
    # Create user
    user_data = {"email": "test@example.com", "name": "Test User"}
    create_response = client.post("/api/users", json=user_data)
    user_id = create_response.json()["id"]
    
    # Get user
    response = client.get(f"/api/users/{user_id}")
    assert response.status_code == 200
    assert response.json()["id"] == user_id

def test_get_nonexistent_user():
    """Test getting a non-existent user returns 404"""
    response = client.get("/api/users/999")
    assert response.status_code == 404

def test_update_user():
    """Test updating a user"""
    # Create user
    user_data = {"email": "test@example.com", "name": "Test User"}
    create_response = client.post("/api/users", json=user_data)
    user_id = create_response.json()["id"]
    
    # Update user
    update_data = {"name": "Updated User"}
    response = client.put(f"/api/users/{user_id}", json=update_data)
    assert response.status_code == 200
    assert response.json()["name"] == "Updated User"

def test_delete_user():
    """Test deleting a user"""
    # Create user
    user_data = {"email": "test@example.com", "name": "Test User"}
    create_response = client.post("/api/users", json=user_data)
    user_id = create_response.json()["id"]
    
    # Delete user
    response = client.delete(f"/api/users/{user_id}")
    assert response.status_code == 204
    
    # Verify deleted
    get_response = client.get(f"/api/users/{user_id}")
    assert get_response.status_code == 404
