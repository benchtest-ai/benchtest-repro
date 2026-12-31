# repro-video008 重現包
- 來源：kit6（2026-12-30 下載驗證 183 檔失敗 0，ACE 跳過明標）+ kit5 needle 32K/65K。
- raw/ 內為原始 JSON 逐字副本（prompts/outputs/digest 皆原始檔真值，無假 hash）。
- 計分：scoring-kit6-stage1.md（程式計分+手動 neg/coding 調整）；排除 cond_1_guard/date_1_guard 兩壞題 → 22 題口徑。
- 環境：RTX 5080 16GB、Ollama、Q4_K_M（quant 段 Q8_0 對照）、API fee: $0（硬體已擁有；電費依 kWh）、RSS 未測。
- 一鍵重跑說明：在 Ollama 拉同名模型，依 raw JSON 內 prompt 逐字送出（needle 需 num_ctx 131072），
  以 scoring 檔 rubric 判分；每題 1 次嘗試、0 重試。
- 公開連結：本 repo（video-008/）
