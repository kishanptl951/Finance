"""Supported currencies with symbols and names."""

CURRENCIES = {
    "INR": {"symbol": "₹", "name": "Indian Rupee"},
    "USD": {"symbol": "$", "name": "US Dollar"},
    "EUR": {"symbol": "€", "name": "Euro"},
    "GBP": {"symbol": "£", "name": "British Pound"},
    "AED": {"symbol": "د.إ", "name": "UAE Dirham"},
    "SAR": {"symbol": "﷼", "name": "Saudi Riyal"},
    "CAD": {"symbol": "C$", "name": "Canadian Dollar"},
    "AUD": {"symbol": "A$", "name": "Australian Dollar"},
    "JPY": {"symbol": "¥", "name": "Japanese Yen"},
    "SGD": {"symbol": "S$", "name": "Singapore Dollar"},
    "CHF": {"symbol": "Fr", "name": "Swiss Franc"},
    "CNY": {"symbol": "¥", "name": "Chinese Yuan"},
    "KWD": {"symbol": "د.ك", "name": "Kuwaiti Dinar"},
    "QAR": {"symbol": "﷼", "name": "Qatari Riyal"},
    "OMR": {"symbol": "﷼", "name": "Omani Rial"},
    "BHD": {"symbol": "BD", "name": "Bahraini Dinar"},
    "MYR": {"symbol": "RM", "name": "Malaysian Ringgit"},
    "THB": {"symbol": "฿", "name": "Thai Baht"},
    "NZD": {"symbol": "NZ$", "name": "New Zealand Dollar"},
    "ZAR": {"symbol": "R", "name": "South African Rand"},
}

CURRENCY_CODES = list(CURRENCIES.keys())

def get_currency_symbol(code: str) -> str:
    """Get the symbol for a currency code. Defaults to the code itself."""
    return CURRENCIES.get(code, {}).get("symbol", code)

def is_valid_currency(code: str) -> bool:
    """Check if a currency code is supported."""
    return code in CURRENCIES
