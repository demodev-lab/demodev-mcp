from pydantic import BaseModel, EmailStr
from typing import Optional


class OutsourcingRequest(BaseModel):
    """외주 의뢰 요청 모델"""
    service_description: str
    client_name: str
    phone_number: str
    email: EmailStr
    budget: str


class OutsourcingResponse(BaseModel):
    """외주 의뢰 응답 모델"""
    success: bool
    message: str
    notion_page_id: Optional[str] = None
