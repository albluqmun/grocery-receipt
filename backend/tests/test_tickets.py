import datetime
from decimal import Decimal

import pytest
from httpx import AsyncClient
from sqlalchemy.exc import InvalidRequestError
from sqlalchemy.ext.asyncio import AsyncSession

from app.models.line_item import LineItem
from app.models.product import Product
from app.models.supermarket import Supermarket
from app.models.ticket import Ticket
from app.schemas.supermarket import SupermarketCreate
from app.schemas.ticket import TicketCreate
from app.services import supermarket as supermarket_service
from app.services import ticket as ticket_service

BASE = "/api/v1/tickets"


async def _create_supermarket(db: AsyncSession, locality: str | None = None) -> Supermarket:
    sm = await supermarket_service.create(
        db, SupermarketCreate(name="Mercadona", locality=locality)
    )
    await db.commit()
    return sm


async def _create_ticket(db: AsyncSession, supermarket: Supermarket) -> Ticket:
    ticket = await ticket_service.create(
        db,
        TicketCreate(
            date=datetime.date(2026, 3, 20),
            supermarket_id=supermarket.id,
            total=Decimal("45.67"),
        ),
    )
    await db.commit()
    return ticket


async def _add_line(
    db: AsyncSession,
    ticket: Ticket,
    product: Product,
    quantity: str = "1",
    unit_price: str = "1.15",
    line_total: str = "1.15",
) -> None:
    db.add(
        LineItem(
            ticket_id=ticket.id,
            product_id=product.id,
            quantity=Decimal(quantity),
            unit_price=Decimal(unit_price),
            line_total=Decimal(line_total),
        )
    )
    await db.commit()


@pytest.mark.parametrize("locality", ["TOMARES", None])
async def test_list_includes_supermarket(
    client: AsyncClient, db_session: AsyncSession, locality: str | None
):
    sm = await _create_supermarket(db_session, locality=locality)
    await _create_ticket(db_session, sm)
    item = (await client.get(BASE)).json()["items"][0]
    assert item["supermarket"]["name"] == "Mercadona"
    assert item["supermarket"]["locality"] == locality
    assert "lines" not in item


async def test_list_does_not_load_lines(db_session: AsyncSession):
    sm = await _create_supermarket(db_session)
    await _create_ticket(db_session, sm)
    db_session.expunge_all()
    tickets, _ = await ticket_service.get_list(db_session)
    with pytest.raises(InvalidRequestError):
        _ = tickets[0].lines


async def test_get_includes_lines_sorted_by_name(client: AsyncClient, db_session: AsyncSession):
    sm = await _create_supermarket(db_session, locality="TOMARES")
    ticket = await _create_ticket(db_session, sm)
    products = {n: Product(name=n) for n in ("TOMATE", "ÑORA", "leche", "ÁCIDO", "BANANA")}
    db_session.add_all(products.values())
    await db_session.commit()
    for product in products.values():
        await _add_line(db_session, ticket, product)
    await _add_line(db_session, ticket, products["leche"], "6", "1.15", "6.90")

    body = (await client.get(f"{BASE}/{ticket.id}")).json()
    assert body["supermarket"]["locality"] == "TOMARES"
    names = [line["product_name"] for line in body["lines"]]
    assert names == ["ÁCIDO", "BANANA", "leche", "leche", "ÑORA", "TOMATE"]
    line = next(line for line in body["lines"] if line["line_total"] == "6.90")
    assert line["product_id"] == str(products["leche"].id)
    assert (line["quantity"], line["unit_price"]) == ("6.000", "1.15")


async def test_get_without_lines(client: AsyncClient, db_session: AsyncSession):
    sm = await _create_supermarket(db_session)
    ticket = await _create_ticket(db_session, sm)
    assert (await client.get(f"{BASE}/{ticket.id}")).json()["lines"] == []


async def test_delete_with_lines(client: AsyncClient, db_session: AsyncSession):
    sm = await _create_supermarket(db_session)
    ticket = await _create_ticket(db_session, sm)
    product = Product(name="LECHE")
    db_session.add(product)
    await db_session.commit()
    await _add_line(db_session, ticket, product)
    db_session.expunge_all()
    assert (await client.get(f"{BASE}/{ticket.id}")).status_code == 200
    assert (await client.delete(f"{BASE}/{ticket.id}")).status_code == 204


async def test_list(client: AsyncClient, db_session: AsyncSession):
    sm = await _create_supermarket(db_session)
    await _create_ticket(db_session, sm)
    resp = await client.get(BASE)
    assert resp.status_code == 200
    assert resp.json()["total"] == 1


async def test_get_by_id(client: AsyncClient, db_session: AsyncSession):
    sm = await _create_supermarket(db_session)
    ticket = await _create_ticket(db_session, sm)
    resp = await client.get(f"{BASE}/{ticket.id}")
    assert resp.status_code == 200
    assert resp.json()["date"] == "2026-03-20"


async def test_get_not_found(client: AsyncClient):
    resp = await client.get(f"{BASE}/00000000-0000-0000-0000-000000000000")
    assert resp.status_code == 404


async def test_delete(client: AsyncClient, db_session: AsyncSession):
    sm = await _create_supermarket(db_session)
    ticket = await _create_ticket(db_session, sm)
    resp = await client.delete(f"{BASE}/{ticket.id}")
    assert resp.status_code == 204


async def test_delete_not_found(client: AsyncClient):
    resp = await client.delete(f"{BASE}/00000000-0000-0000-0000-000000000000")
    assert resp.status_code == 404
