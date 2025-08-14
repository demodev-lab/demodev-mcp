from notion_client import Client
import os
from typing import Dict, Any
import logging

logger = logging.getLogger(__name__)


class NotionService:
    """Notion API 서비스 클래스"""
    
    def __init__(self):
        self.token = os.environ.get("NOTION_TOKEN")
        self.database_id = os.environ.get("NOTION_DATABASE_ID")
        
        if not self.token:
            raise ValueError("NOTION_TOKEN 환경 변수가 설정되지 않았습니다.")
        if not self.database_id:
            raise ValueError("NOTION_DATABASE_ID 환경 변수가 설정되지 않았습니다.")
            
        self.client = Client(auth=self.token)
    
    def create_outsourcing_entry(self, data: Dict[str, Any]) -> str:
        """
        Notion 데이터베이스에 외주 의뢰 생성
        
        Args:
            data: 외주 의뢰 데이터
                - service_description: 서비스 설명
                - client_name: 의뢰인 이름
                - phone_number: 연락처
                - email: 이메일
                - budget: 예산
        
        Returns:
            생성된 페이지 ID
        """
        try:
            response = self.client.pages.create(
                parent={"database_id": self.database_id},
                properties={
                    "서비스명": {
                        "title": [
                            {
                                "text": {
                                    "content": data["service_description"]
                                }
                            }
                        ]
                    },
                    "이름": {
                        "rich_text": [
                            {
                                "text": {
                                    "content": data["client_name"]
                                }
                            }
                        ]
                    },
                    "연락처": {
                        "phone_number": data["phone_number"]
                    },
                    "이메일": {
                        "email": data["email"]
                    },
                    "예산": {
                        "rich_text": [
                            {
                                "text": {
                                    "content": data["budget"]
                                }
                            }
                        ]
                    }
                }
            )
            
            logger.info(f"Notion 페이지 생성 성공: {response['id']}")
            return response["id"]
            
        except Exception as e:
            logger.error(f"Notion 페이지 생성 실패: {str(e)}")
            raise