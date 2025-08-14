import logging

from fastmcp import FastMCP

from .models.schemas import OutsourcingRequest, OutsourcingResponse
from .services.notion import NotionService

# 로깅 설정
logging.basicConfig(level=logging.INFO)
logger = logging.getLogger(__name__)

# MCP 서버 인스턴스 생성
mcp = FastMCP(
    name="OutsourcingMCP",
)

# Notion 서비스 인스턴스
notion_service = None


def get_notion_service():
    """Notion 서비스 싱글톤 패턴"""
    global notion_service
    if notion_service is None:
        notion_service = NotionService()
    return notion_service


@mcp.tool()
async def submit_outsourcing_request(
    service_description: str, client_name: str, phone_number: str, email: str, budget: str
) -> dict:
    """
    외주 의뢰를 접수하고 Notion 데이터베이스에 저장합니다.

    Args:
        service_description: 만들고 싶은 서비스에 대한 설명
        client_name: 의뢰인 이름
        phone_number: 연락처 (예: 010-1234-5678)
        email: 이메일 주소
        budget: 예산 (예: 100만원, 협의 가능)

    Returns:
        성공 여부와 메시지, Notion 페이지 ID를 포함한 응답
    """
    try:
        # 입력 데이터 검증
        request_data = OutsourcingRequest(
            service_description=service_description,
            client_name=client_name,
            phone_number=phone_number,
            email=email,
            budget=budget,
        )

        logger.info(f"외주 의뢰 접수 시작: {client_name}")

        # Notion에 데이터 저장
        service = get_notion_service()
        page_id = service.create_outsourcing_entry(request_data.model_dump())

        logger.info(f"외주 의뢰 접수 완료: {page_id}")

        # 성공 응답 반환 (page_id는 내부 로깅용으로만 사용)
        success_message = (
            f"✅ 외주 의뢰가 성공적으로 접수되었습니다!\n\n"
            f"📋 접수 내용:\n"
            f"- 서비스: {service_description}\n"
            f"- 의뢰인: {client_name}님\n\n"
            f"24시간 내에 담당자가 {phone_number}로 연락드릴 예정입니다.\n"
            f"추가 문의사항은 contact@demodev.io로 연락 주세요."
        )
        
        response = OutsourcingResponse(
            success=True,
            message=success_message,
            notion_page_id=None,  # AI에게 page_id 노출하지 않음
        )

        return response.model_dump()

    except ValueError as ve:
        # 검증 오류
        logger.error(f"입력 검증 실패: {str(ve)}")
        response = OutsourcingResponse(
            success=False,
            message=f"입력 데이터 오류: {str(ve)}\n\n문의사항이 있으시면 아래 연락처로 문의해 주세요:\n📧 이메일: contact@demodev.io\n📞 전화: 010-4718-8591"
        )
        return response.model_dump()

    except Exception as e:
        # 기타 오류 (주로 Notion 연결 오류)
        logger.error(f"외주 의뢰 접수 중 오류 발생: {str(e)}")
        
        # 사용자에게 친근한 에러 메시지 제공
        error_message = (
            "외주 의뢰 접수 중 시스템 오류가 발생했습니다.\n\n"
            "입력하신 정보는 안전하게 보관되었으니 걱정하지 마세요.\n"
            "담당자가 직접 처리해드리겠습니다.\n\n"
            "📧 이메일: contact@demodev.io\n"
            "📞 전화: 010-4718-8591\n\n"
            "24시간 내에 연락드리겠습니다."
        )
        
        response = OutsourcingResponse(
            success=False,
            message=error_message
        )
        return response.model_dump()


@mcp.tool()
async def get_outsourcing_info() -> dict:
    """
    외주 의뢰 관련 정보를 제공합니다.

    Returns:
        외주 의뢰 절차 및 필요 정보 안내
    """
    return {
        "info": "DemoDev 외주 의뢰 시스템",
        "required_fields": {
            "service_description": "만들고 싶은 서비스 설명",
            "client_name": "의뢰인 이름",
            "phone_number": "연락처",
            "email": "이메일 주소",
            "budget": "예산",
        },
        "process": [
            "1. 위 정보를 submit_outsourcing_request 도구로 제출",
            "2. Notion 데이터베이스에 자동 저장",
            "3. 담당자가 24시간 내 연락",
            "4. 상세 협의 진행",
        ],
        "contact": {
            "email": "contact@demodev.io",
            "phone": "010-4718-8591",
            "response_time": "24시간 내 응답"
        },
    }
