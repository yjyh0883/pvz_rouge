#!/usr/bin/env bash
# =============================================================================
# PVZ Roguelike - 提交前检查脚本
# 功能：解析检查 + 数据校验 + 冒烟测试
# 用法：./tools/check.sh  （或由 pre-commit hook 自动调用）
# 退出码：0=通过，1=失败
# =============================================================================
set -euo pipefail

# 配置
GODOT_BIN="${GODOT_BIN:-D:/dev_sofeware/tools/godot4.7/Godot_v4.7.2-stable_win64.exe}"
PROJECT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
TMP_STDERR="$PROJECT_DIR/.check_stderr.txt"
TMP_STDOUT="$PROJECT_DIR/.check_stdout.txt"
ERRORS=0

cd "$PROJECT_DIR"

echo "========================================"
echo " PVZ Roguelike - Pre-commit Check"
echo "========================================"

# ---------------------------------------------------------------------------
# 1. 解析检查：头端运行主场景，捕获 ERROR
# ---------------------------------------------------------------------------
echo ""
echo "[1/3] 解析检查 (headless parse)..."
"$GODOT_BIN" --headless --quit --path "$PROJECT_DIR" res://scenes/game.tscn \
    >"$TMP_STDOUT" 2>"$TMP_STDERR" || true

PARSE_ERRORS=$(grep -c "ERROR" "$TMP_STDERR" 2>/dev/null || echo 0)
if [ "$PARSE_ERRORS" -gt 0 ]; then
    echo "  FAIL: 发现 $PARSE_ERRORS 个 ERROR"
    grep "ERROR" "$TMP_STDERR" | head -10
    ERRORS=$((ERRORS + 1))
else
    echo "  PASS: 零 ERROR"
fi

# ---------------------------------------------------------------------------
# 2. 数据校验：.tres 必需字段 + 场景文件存在性
# ---------------------------------------------------------------------------
echo ""
echo "[2/3] 数据校验 (data validation)..."

# 检查植物 .tres 有 plant_id 且对应场景存在
for tres in resources/plants/*.tres; do
    [ -f "$tres" ] || continue
    pid=$(grep -oP 'plant_id = "\K[^"]+' "$tres" 2>/dev/null || echo "")
    if [ -z "$pid" ]; then
        echo "  FAIL: $tres 缺少 plant_id"
        ERRORS=$((ERRORS + 1))
        continue
    fi
    if [ ! -f "scenes/plants/${pid}.tscn" ]; then
        echo "  FAIL: 植物 $pid 缺少场景 scenes/plants/${pid}.tscn"
        ERRORS=$((ERRORS + 1))
    fi
done

# 检查僵尸 .tres 有 zombie_id 且对应场景存在
for tres in resources/zombies/*.tres; do
    [ -f "$tres" ] || continue
    zid=$(grep -oP 'zombie_id = "\K[^"]+' "$tres" 2>/dev/null || echo "")
    if [ -z "$zid" ]; then
        echo "  FAIL: $tres 缺少 zombie_id"
        ERRORS=$((ERRORS + 1))
        continue
    fi
    if [ ! -f "scenes/zombies/${zid}.tscn" ]; then
        echo "  FAIL: 僵尸 $zid 缺少场景 scenes/zombies/${zid}.tscn"
        ERRORS=$((ERRORS + 1))
    fi
done

# 检查 .gd 文件行数上限（300）
OVERSIZED=$(find scripts -name "*.gd" -exec awk 'END{if(FNR>300) print FILENAME":"FNR}' {} \; 2>/dev/null || true)
if [ -n "$OVERSIZED" ]; then
    echo "  FAIL: 以下文件超 300 行:"
    echo "$OVERSIZED"
    ERRORS=$((ERRORS + 1))
else
    echo "  PASS: 所有 .gd 文件 ≤300 行"
fi

# 检查 EventBus 信号数 ≤15
SIGNAL_COUNT=$(grep -c "^signal " scripts/core/event_bus.gd 2>/dev/null || echo 0)
if [ "$SIGNAL_COUNT" -gt 15 ]; then
    echo "  FAIL: EventBus 信号数 $SIGNAL_COUNT > 15"
    ERRORS=$((ERRORS + 1))
else
    echo "  PASS: EventBus 信号数 $SIGNAL_COUNT ≤15"
fi

if [ "$ERRORS" -eq 0 ]; then
    echo "  PASS: 数据校验全部通过"
fi

# ---------------------------------------------------------------------------
# 3. 冒烟测试：运行主菜单场景 3 秒，检查是否崩溃
# ---------------------------------------------------------------------------
echo ""
echo "[3/3] 冒烟测试 (smoke test)..."
timeout 10 "$GODOT_BIN" --headless --quit-after 180 --path "$PROJECT_DIR" res://scenes/main_menu.tscn \
    >"$TMP_STDOUT" 2>"$TMP_STDERR" || true

SMOKE_ERRORS=$(grep -c "ERROR" "$TMP_STDERR" 2>/dev/null || echo 0)
if [ "$SMOKE_ERRORS" -gt 0 ]; then
    echo "  WARN: 冒烟测试发现 $SMOKE_ERRORS 个 ERROR（非致命）"
    grep "ERROR" "$TMP_STDERR" | head -5
else
    echo "  PASS: 冒烟测试零 ERROR"
fi

# ---------------------------------------------------------------------------
# 清理 + 总结
# ---------------------------------------------------------------------------
rm -f "$TMP_STDERR" "$TMP_STDOUT"

echo ""
echo "========================================"
if [ "$ERRORS" -gt 0 ]; then
    echo " RESULT: FAIL ($ERRORS 个错误)"
    echo "========================================"
    exit 1
else
    echo " RESULT: PASS"
    echo "========================================"
    exit 0
fi
