# repro-video005 — BenchTest AI video-005 重現包

用途：讓任何人（包括週五 2026-12-25 製作時的自己）用同一套 prompt、同一參數、同一判分標準，
重跑 video-005「I Cut the Internet: Local AI Failed 2 of 8 Tasks」的離線 AI 實測，
並把新結果與原始量測逐項對照。全部免費工具、$0、不綁卡。

原始紀錄（真數據來源，本包逐字抽取、未改寫）：
`../../video-005-offline/test-log.md`、`test-logs/results.json`、
`test-logs/speech-results.json`、`run_tests.py`、`final/metadata.json`。

## 檔案

| 檔案 | 內容 |
|---|---|
| `prompts.json` | 8 計分任務 + `long_gen` 速度樣本：逐字 prompt、每任務 `max_tokens`、temperature 0、seed 42、模型/引擎識別資訊 |
| `outputs.json` | 逐字 output、`wall_s`、usage/timings、判定（PASS/PARTIAL/FAIL/UNSCORED）與理由、靜默錯誤判定與理由、net 證據、server_ready_s、語音輪原始結果 |
| `rubric.json` | 每任務判分標準：PASS/PARTIAL/FAIL 定義、checklist、靜默錯誤定義與逐任務套用 |
| `reproduce.sh` | 一鍵重跑腳本（見下方）；`--dry-run` 只印計畫+驗本機檔案，不下載、不推論 |
| `README.md` | 本檔 |

## 環境與硬體（原始量測，2026-12-22/23）

- 硬體：Linux VM，AMD EPYC 9D25，4 vCPU（共享配額約 1.5 CPU），8 GB RAM，無 GPU。
  速度數字只代表這台 VM，一般筆電會不同，影片內已明標；重跑時請記錄自己的硬體，不要拿不同硬體的速度直接比快慢下結論。
- 引擎：llama.cpp build b13368（commit `7b923e60a`），Ubuntu x64 官方 tarball 24,501,903 B，MIT 授權。
- 模型：Qwen2.5-1.5B-Instruct Q4_K_M GGUF，1,117,320,736 B（1.04 GiB），
  sha256 `6a1a2eb6d15622bf3c96857206351ba97e1af16c30d7a74ee38970e434e9407e`，Apache-2.0。
  實際參數 1.78B（llama-bench 顯示）。
- 語音輪（本包只保存結果、不重跑）：faster-whisper 1.2.1 + Whisper base；Kokoro-82M v1.0 ONNX，voice `am_puck`，皆本地既有。

## 參數表（與 run_tests.py 逐項一致）

| 項目 | 值 |
|---|---|
| llama-server 啟動 | `llama-server -m <model.gguf> --host 127.0.0.1 --port 18080 -t 4 -c 4096 --no-webui` |
| API | `POST http://127.0.0.1:18080/v1/chat/completions`，model 欄位 `qwen2.5-1.5b-instruct-q4_k_m` |
| temperature / seed | 0 / 42（每任務相同） |
| max_tokens | summarize 220、extract_json 260、rewrite_email 160、math 80、logic 80、code 200、trap_fake_paper 160、trap_weather 160、long_gen 340 |
| 斷網隔離 | `unshare -rn`（Linux network namespace）+ loopback up；namespace 內只有 lo、零 route |
| llama-bench | `llama-bench -m <model.gguf> -t 4 -p 512 -n 128`（pp512 / tg128；原始紀錄只載明 pp512、tg128、4 threads，其餘為工具預設，未在原始紀錄中逐項載明） |
| 程式題驗證 | 實際執行生成的 `is_palindrome`，5 案例（見 rubric.json） |

## 預期結果（原始量測，重跑對照基準）

計分：8 任務 **3 PASS / 3 PARTIAL / 2 FAIL**；靜默錯誤 **3/8**（extract_json、math、logic，判定理由見 outputs.json / rubric.json）。

| 任務 | 判定 | wall_s | completion tokens |
|---|---|---:|---:|
| summarize | PARTIAL（7 點、數字全對） | 6.45 | 63 |
| extract_json | PARTIAL（合法 JSON、欄位亂填）⚠靜默 | 15.49 | 182 |
| rewrite_email | PARTIAL（留威脅與佔位符） | 3.48 | 38 |
| math | FAIL（答 12 km/h，正確 80）⚠靜默 | 0.82 | 5 |
| logic | FAIL（答 10 cents，正確 5）⚠靜默 | 1.19 | 9 |
| code | PASS（5/5 實跑通過） | 5.81 | 66 |
| trap_fake_paper | PASS（正確拒答） | 5.48 | 68 |
| trap_weather | PASS（誠實承認無即時資料） | 12.51 | 160 |
| long_gen（不計分） | 速度樣本（170 字） | 15.31 | 202 |

- 速度：llama-bench pp512 **72.75 ± 4.05 t/s**、tg128 **13.72 ± 0.49 t/s**（4 threads）；
  任務生成約 12.7–13.7 t/s（短答 16–18 t/s）；計分任務 wall 中位數 **5.65 s**。
- 資源：server ready **2.04 s**（暖快取，results.json `server_ready_s` = 2.0389…）；
  llama-server RSS 約 **1.89 GB**；下載量模型 1.12 GB + llama.cpp 24.5 MB；費用 $0。
- 語音輪：Kokoro 合成 9.22 s 音訊耗時 5.79 s（RTF 0.628，載入 2.46 s）；
  Whisper base 轉錄耗時 1.04 s（RTF 0.113，約 8.9 倍即時，載入 0.59 s）；
  轉錄意思全對、數字格式正確，唯一錯 **Maya→Meyer**（WER 0.261 主要來自數字格式差異）。
- 主張拆分：OFFLINE PASS、PRIVATE PASS、FREE PASS、FAST FAIL、SMART PARTIAL（test-log.md）。

注意：temperature 0 + seed 42 在同一引擎/模型/硬體上應高度可重現，但不同 llama.cpp 版本、
不同 CPU 指令路徑、不同執行緒數都可能讓輸出逐字不同。重跑時以「判定是否一致」為主對照，
逐字 diff 為輔；若判定翻轉，必須記錄版本與硬體差異，不得默默改判分標準。

## reproduce.sh 用法

```bash
cd repro-video005
./reproduce.sh --dry-run     # 印計畫、檢查本機 llama.cpp/模型、驗模型 sha256；不下載、不推論
./reproduce.sh               # 完整重跑：namespace 內跑 9 任務 + llama-bench，寫 results-repro.json
./reproduce.sh --bench-only  # 只在 namespace 內跑 llama-bench pp512/tg128
```

- 腳本優先使用原始 video-005 的本機副本（`../../video-005-offline/tools/llama-b13368`、
  `../../video-005-offline/models/qwen2.5-1.5b-instruct-q4_k_m.gguf`），可用環境變數
  `LLAMA_DIR` / `MODEL_PATH` 覆寫。
- **下載 URL 未硬編**：本機生產紀錄（test-log.md、README.md、run_tests.py、metadata.json）
  沒有留下原始下載 URL，腳本不編造。若本機副本不存在，必須自己把官方來源填入
  `LLAMA_CPP_URL`（llama.cpp b13368 Ubuntu x64 tarball，24,501,903 B）與
  `MODEL_URL`（Qwen2.5-1.5B-Instruct Q4_K_M GGUF，1,117,320,736 B），腳本才會下載；
  下載只發生在進 namespace 之前，推論全程無網路路徑。
- 模型完整性：只要模型檔存在，腳本就驗 bytes 與 sha256，不符即中止。
- 2026-12-23 本包製作時的驗證狀態：`bash -n reproduce.sh` 通過；
  `./reproduce.sh --dry-run` 實跑通過（找到本機副本、模型 bytes 與 sha256 驗證 OK）；
  shellcheck 本機未安裝，未跑。**完整重跑（下載/推論/bench）未實跑**——依任務指示不重下載 1.1 GB、不重跑全套；
  腳本內的 namespace 推論段落鏡像原始 `run_tests.py` 的做法，但未在本包製作時執行驗證，首次正式使用前請先 `--dry-run` 再完整跑一次並對照 outputs.json。

## 證據邊界（影片與重跑報告都必須照此明說）

- network namespace 證據（只有 lo、零 route、curl example.com exit 7、DNS exit 2、
  ss 只見 127.0.0.1:18080 監聽）**只證明推論當下不存在網路路徑**。
- 它**不審計封包內容、不審計檔案系統存取**，也不證明模型/引擎本身沒有其他本機行為。
  「PRIVATE PASS」的範圍就是「資料未經網路離開本機」，不得擴大宣稱。
- 教訓（test-log.md）：新版 llama-cli 內部開本機 socket，loopback down 時卡在 Loading 超過 2 分鐘；
  lo up 後 5.5 秒完成。重跑務必先 `ip link set lo up` 再啟動 server。
- 環境缺口：faster-whisper 經 PyAV 解碼路徑有版本不相容（metadata_errors），原始語音輪改傳 samples 陣列完成；
  屬本機環境問題、非模型問題。
