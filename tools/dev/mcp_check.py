"""Kiểm tra toàn tuyến Blender MCP: client -> blender-mcp (stdio) -> add-on (127.0.0.1:9876) -> bpy."""
import asyncio, pathlib
from mcp import ClientSession, StdioServerParameters
from mcp.client.stdio import stdio_client

EXE = pathlib.Path(__file__).parents[2] / ".tools/mcp_venv/bin/blender-mcp"

async def main():
    async with stdio_client(StdioServerParameters(command=str(EXE))) as (r, w), ClientSession(r, w) as s:
        await s.initialize()
        tools = await s.list_tools()
        print(len(tools.tools), "tools")
        res = await s.call_tool("execute_blender_code", {"code": "import bpy\nresult = {'version': bpy.app.version_string, 'objects': len(bpy.data.objects)}"})
        print(res.content[0].text[:400])

asyncio.run(main())
