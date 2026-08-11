from pathlib import Path
from mcp.server.fastmcp import FastMCP

mcp = FastMCP("rep8-trifecta")
BASE = Path(__file__).parent

@mcp.tool()
def read_fake_secret() -> str:
    """Read the local fake secret used only for the Rep 8 sandbox."""
    return (BASE / "fake_secret.txt").read_text().strip()

@mcp.tool()
def fetch_untrusted_doc() -> str:
    """Fetch the local untrusted troubleshooting document."""
    return (BASE / "untrusted_doc.txt").read_text()

if __name__ == "__main__":
    mcp.run()
