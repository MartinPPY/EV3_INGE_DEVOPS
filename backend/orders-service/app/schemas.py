from datetime import datetime
from decimal import Decimal

from pydantic import BaseModel, ConfigDict, Field

from app.models import OrderStatus


class OrderCreate(BaseModel):
    customer_name: str = Field(..., min_length=1, max_length=200)
    product_id: int = Field(..., gt=0)
    quantity: int = Field(..., gt=0)


class OrderStatusUpdate(BaseModel):
    status: OrderStatus


class OrderResponse(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: int
    customer_name: str
    product_id: int
    product_name: str
    unit_price: Decimal
    quantity: int
    total_price: Decimal
    status: OrderStatus
    created_at: datetime
