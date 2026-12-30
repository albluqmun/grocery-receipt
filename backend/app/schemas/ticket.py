import datetime
import uuid
from decimal import Decimal

from pydantic import BaseModel, ConfigDict, Field

from app.schemas.supermarket import SupermarketRead


class TicketCreate(BaseModel):
    date: datetime.date
    supermarket_id: uuid.UUID
    total: Decimal = Field(gt=0, max_digits=10, decimal_places=2)
    invoice_number: str | None = None
    pdf_hash: str | None = None
    drive_file_id: str | None = None


class TicketUpdate(BaseModel):
    date: datetime.date | None = None
    supermarket_id: uuid.UUID | None = None
    total: Decimal | None = Field(default=None, gt=0, max_digits=10, decimal_places=2)


class TicketRead(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: uuid.UUID
    date: datetime.date
    supermarket_id: uuid.UUID
    supermarket: SupermarketRead
    total: Decimal
    drive_file_id: str | None = None
    created_at: datetime.datetime
    updated_at: datetime.datetime


class TicketLineRead(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: uuid.UUID
    product_id: uuid.UUID
    product_name: str
    quantity: Decimal
    unit_price: Decimal
    line_total: Decimal


class TicketDetailRead(TicketRead):
    lines: list[TicketLineRead]
