# Code Generation Options for Wado

## Executive Summary

Wadoに適したコード生成メカニズムを検討するため、12言語のアプローチを調査しました。ランタイムリフレクションを避け、コンパイル時に黒魔術をコントロール可能な範囲に収めるために、以下の3つの選択肢を提案します:

1. **Option A: 拡張されたcomptime（Zig-like）** - 現在のTagged Template Literalsを一般化
2. **Option B: Attribute Processors（Rust/Java-like）** - 属性ベースのコード生成
3. **Option C: ハイブリッドアプローチ** - Tier分けされた段階的システム

**推奨**: Option C（ハイブリッド）をベースに、Tier 1から段階的に実装

---

## Wadoの現状分析

### 既存のメタプログラミング機能

1. **Tagged Template Literals** (WEP 2026-01-10)
   - コンパイル時に純粋関数を実行
   - 構文: `tag`literal`` → `fn tag(String) -> T`
   - 例: `base64`SGVsbG8=`` → `Array<u8>`
   - 制約: エフェクトなし関数のみ、I/Oなし

2. **Type Stringification** (WEP 2026-01-16)
   - `builtin::inspect()` でコンパイラが型情報から文字列生成
   - すべての型で自動的に動作
   - デリゲートマクロ不要で動作

3. **属性システム**
   - `#![no_prelude]`, `#[hidden]` など一部サポート
   - ユーザー定義属性はまだサポートされていない

### Wadoの設計制約

| 制約 | 理由 | 影響 |
|------|------|------|
| **マクロは意図的にサポートしない** | 複雑性の回避 | 別のメタプログラミング手段が必要 |
| **決定論的実行を重視** | 再現可能ビルド | I/Oは制限すべき |
| **WebAssembly/WASIターゲット** | サンドボックス哲学 | コンパイル時もサンドボックス化が望ましい |
| **GCベースのメモリモデル** | 参照の自由度 | コンパイル時も同様の自由度を提供可能 |
| **エフェクトシステム** | 副作用の明示 | コンパイル時実行もエフェクトで制御可能 |

### 解決すべき課題

1. **シリアライゼーション/デシリアライゼーション**
   - JSON, MessagePack, Protobufなどの型安全なコード生成
   - 現状: 手書きまたはruntime reflection（避けたい）

2. **ボイラープレート削減**
   - Getter/setter, Builder pattern, Default implementations
   - 現状: 手書き（煩雑）

3. **DSL統合**
   - SQL, Regex, GraphQLなどの型安全な統合
   - 現状: Tagged Template Literalsで一部対応可能

4. **WIT/Component Model統合**
   - WITファイルからWadoコード生成
   - 現状: `wado-from-wit`で外部ツールとして実装

5. **型レベルプログラミング**
   - トレイト実装の自動導出
   - 現状: 手書き

---

## Option A: 拡張されたcomptime（Zig-like）

### 概要

現在のTagged Template Literalsを一般化し、Zigの`comptime`のような包括的なコンパイル時実行システムに拡張します。

### 設計

#### 基本構文

```wado
// comptime ブロック - コンパイル時に実行
comptime {
    // この中のコードはコンパイル時に実行される
    let fields = builtin::type_info(Point).fields;
    for let field of fields {
        println(`Field: {field.name} of type {field.type}`);
    }
}

// comptime 変数 - コンパイル時に計算
const FACTORIAL_10 = comptime factorial(10);

// comptime パラメータ - ジェネリックとして機能
fn make_array(comptime T: Type, comptime size: i32) -> Array<T> {
    let arr = Array::<T>::with_capacity(size);
    for let mut i = 0; i < size; i += 1 {
        arr.append(T::default());
    }
    return arr;
}
```

#### 型イントロスペクション

```wado
// builtin::type_info で型情報を取得
struct Point { x: i32, y: i32 }

comptime {
    let info = builtin::type_info(Point);
    // info.kind == TypeKind::Struct
    // info.fields == [FieldInfo { name: "x", type: i32 }, FieldInfo { name: "y", type: i32 }]
}

// 型情報を使ったジェネリック関数
fn field_count(comptime T: Type) -> i32 {
    let info = builtin::type_info(T);
    return info.fields.len();
}

const POINT_FIELDS = comptime field_count(Point);  // 2
```

#### コード生成

```wado
// comptime でトレイト実装を生成
impl Point {
    // トレイト実装を自動生成する関数
    comptime {
        derive_debug(Point);
        derive_clone(Point);
    }
}

fn derive_debug(comptime T: Type) {
    let info = builtin::type_info(T);

    // コンパイル時に実装を生成
    impl Debug for T {
        fn debug(&self) -> String {
            let mut s = `{info.name} { `;
            for let i = 0; i < info.fields.len(); i += 1 {
                let field = info.fields[i];
                if i > 0 {
                    s += ", ";
                }
                s += `{field.name}: {builtin::inspect(self.{field.name})}`;
            }
            s += " }";
            return s;
        }
    }
}
```

### メリット

1. **言語の統一性**: 同じWado言語でコンパイル時とランタイムを記述
2. **シンプルな学習曲線**: 新しい構文は`comptime`キーワードのみ
3. **強力な型安全性**: コンパイル時も同じ型システム
4. **決定論的**: I/Oなし、同じ入力→同じ出力
5. **Tagged Template Literalsとの統合**: 既存機能の一般化

### デメリット

1. **I/O不可**: 外部ファイル（WIT, schema）を読めない
2. **実装の複雑性**: コンパイラにインタープリタが必要
3. **コンパイル時間**: 複雑なcomptime処理は遅い
4. **デバッグの難しさ**: コンパイル時エラーの追跡

### Wadoへの適用

**Phase 1: 基本的なcomptime**
- `comptime { ... }` ブロック
- `comptime` 変数
- 純粋関数のコンパイル時実行

**Phase 2: 型イントロスペクション**
- `builtin::type_info(T)` で型情報取得
- 構造体フィールド、トレイト、メソッドの検査

**Phase 3: コード生成**
- `comptime`でトレイト実装生成
- `builtin::emit_code()` のようなAPIで実装追加

---

## Option B: Attribute Processors（Rust/Java-like）

### 概要

Rustのderive macroやJavaのannotation processorのような、属性ベースのコード生成システムを導入します。

### 設計

#### 属性プロセッサの定義

```wado
// プロセッサ定義（特殊な形式）
#[attribute_processor]
pub fn derive_debug(target: TypeInfo) -> GeneratedCode {
    let fields = target.fields;

    // コード生成（準quasiquote形式）
    return code! {
        impl Debug for {target.name} {
            fn debug(&self) -> String {
                let mut s = `{target.name} { `;
                // フィールドループ
                ...
                return s;
            }
        }
    };
}
```

#### 使用方法

```wado
// 属性を使って自動生成
#[derive(Debug, Clone, PartialEq)]
struct Point {
    x: i32,
    y: i32,
}

// カスタム属性
#[derive(Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
struct User {
    user_name: String,
    age: i32,
}
```

#### プロセッサの実装形式

**案1: Wasmプラグイン**
```wado
// プロセッサはWasm componentとして実装
// wado-processor/src/lib.wado

pub fn process_derive_debug(
    target: builtin::TypeInfo
) -> builtin::GeneratedCode {
    // 型情報を受け取り、コード生成
    ...
}
```

**案2: コンパイラ組み込み + ユーザー拡張**
```wado
// 標準派生はコンパイラ組み込み
#[derive(Debug, Clone)]  // コンパイラが直接処理

// カスタム派生はWasmプラグイン
#[derive(Serialize)]  // 外部Wasmを実行
```

### メリット

1. **馴染みやすい**: Rust/Javaユーザーには親しみやすい
2. **宣言的**: 属性で意図が明確
3. **コンパイラとの分離**: プロセッサはプラグインとして実装可能
4. **既存コードを壊さない**: 新しいコードを追加するのみ

### デメリット

1. **別言語/API必要**: プロセッサ実装のためのAPI設計が必要
2. **複雑な設定**: プラグインシステムの管理
3. **デバッグ困難**: 生成コードのエラー追跡
4. **IDE統合**: 生成コードの可視化が課題

### Wadoへの適用

**Phase 1: 組み込み派生**
- `#[derive(Debug, Clone, PartialEq)]` などをコンパイラに組み込み
- 型情報から自動生成

**Phase 2: カスタム属性**
- ユーザー定義属性の読み取り
- 属性情報の取得API

**Phase 3: Wasmプロセッサ**
- Wasmプラグインとしてプロセッサ実装
- サンドボックス化された実行環境

---

## Option C: ハイブリッドアプローチ（推奨）

### 概要

複数のTierを組み合わせ、段階的に機能を提供します。

### Tier 1: Pure Compile-Time Execution（Zig-like）

**対象**: ランタイムリフレクション不要のケース

```wado
// 純粋なコンパイル時実行
comptime {
    let info = builtin::type_info(Point);
    // 型情報を使った処理
}

// Tagged Template Literals（既存機能）
let data = base64`SGVsbG8=`;

// 組み込み派生（最も一般的なケース）
#[derive(Debug, Clone, PartialEq)]
struct Point { x: i32, y: i32 }
```

**特徴**:
- I/Oなし、完全決定論的
- 最速（コンパイラ組み込み）
- 最も安全

### Tier 2: Controlled File I/O（D-like import）

**対象**: スキーマファイル等の読み込みが必要なケース

```wado
// 限定的なファイル読み込み
const SCHEMA = comptime builtin::read_file("schema.wit");
const CONFIG = comptime builtin::read_json("config.json");

// 型安全な統合
#[derive(FromWit)]
#[wit(file = "my-interface.wit")]
struct MyInterface;
```

**特徴**:
- ホワイトリスト形式のファイルアクセス
- ファイルハッシュを記録して再現性確保
- 特定の拡張子のみ許可（.wit, .json, .toml等）

**安全性メカニズム**:
```wado
// コンパイラが記録
// .wado-build/file-hashes.json
{
  "schema.wit": "sha256:abc123...",
  "config.json": "sha256:def456..."
}

// ハッシュ不一致でエラー
// Error: File 'schema.wit' hash mismatch
//   Expected: sha256:abc123...
//   Got:      sha256:xyz789...
```

### Tier 3: External Generation（Go-like）

**対象**: 任意のコード実行が必要なケース

```wado
// ファイル内にコメントで指定
//wado:generate wado run codegen.wado --input schema.proto --output generated.wado

// またはMakefile/build.rs的なスクリプト
```

**特徴**:
- 完全な柔軟性
- 生成コードはリポジトリにコミット
- 明示的で可視的
- コードレビュー可能

### 段階的な実装計画

#### Phase 1: Tier 1基礎（最優先）

**1.1: 組み込み派生**
```wado
#[derive(Debug, Clone, PartialEq)]
struct Point { x: i32, y: i32 }
```
- コンパイラ組み込みとして実装
- `builtin::type_info()` 内部APIを使用
- 最も需要の高いトレイト: Debug, Clone, PartialEq, Eq

**1.2: comptime基礎**
```wado
const FACTORIAL_10 = comptime factorial(10);

comptime {
    // コンパイル時に実行される
    builtin::assert(size_of::<Point>() == 8);
}
```
- 純粋関数のコンパイル時実行
- Tagged Template Literalsの一般化

**1.3: 型イントロスペクション**
```wado
fn generic_debug(comptime T: Type) -> String {
    let info = builtin::type_info(T);
    // フィールド情報などを使った処理
}
```

#### Phase 2: Tier 2基礎（中優先）

**2.1: 限定的ファイルI/O**
```wado
const SCHEMA = comptime builtin::read_text("schema.wit");
```
- ホワイトリスト形式
- ハッシュ記録による再現性
- `.wit`, `.json`, `.toml`のみ許可

**2.2: スキーマ統合**
```wado
#[derive(FromWit)]
#[wit(file = "interface.wit")]
struct MyInterface;
```

#### Phase 3: Tier 3基礎（低優先）

**3.1: 外部生成ツールサポート**
```wado
//wado:generate <command>
```
- ツールチェーンに統合
- 生成コードの管理

#### Phase 4: 高度な機能（将来）

**4.1: ユーザー定義プロセッサ**
```wado
// Wasmプラグインとしてプロセッサ実装
```

**4.2: IDE統合**
- 生成コードのインライン表示
- ジャンプツー定義
- エラーメッセージの改善

---

## 各言語からの教訓

### Zigから学ぶこと

**採用すべき点**:
- `comptime`キーワードの明示性
- 同じ言語でコンパイル時とランタイムを記述
- I/Oなしの決定論的実行
- 型を第一級値として扱う

**避けるべき点**:
- I/Oが一切できない（Tier 2で解決）

### Rustから学ぶこと

**採用すべき点**:
- `#[derive(...)]` 構文の使いやすさ
- プロセス分離によるサンドボックス化
- `cargo expand` のような展開ツール

**避けるべき点**:
- マクロクレートの分離（Wadoは不要）
- 複雑なtoken stream API（型安全なAPIを提供）

### Javaから学ぶこと

**採用すべき点**:
- Read-only AST access（既存コードを壊さない）
- ラウンドベース処理

**避けるべき点**:
- 複雑なAnnotation Processing API
- 遅いコンパイル

### Dから学ぶこと

**採用すべき点**:
- `import()` による限定的ファイルI/O
- String mixinの柔軟性（controlledな形で）

**避けるべき点**:
- 無制限の`import()`（再現性の問題）
- 型安全性のないstring mixin

### Goから学ぶこと

**採用すべき点**:
- 明示的な生成プロセス（`go generate`）
- 生成コードのバージョン管理

**避けるべき点**:
- 自動化の欠如（忘れやすい）

### C#から学ぶこと

**採用すべき点**:
- インクリメンタルコンパイル
- IDEでの生成コード可視化
- 決定論的要求

### Swiftから学ぶこと

**採用すべき点**:
- サンドボックス化プロセス
- 明確な構文（`#macro` vs `@attached`）
- IDE統合（展開表示）

### Nimから学ぶこと

**採用すべき点**:
- 柔軟なマクロシステム
- `staticRead` のようなファイル読み込み（制限付きで）

**避けるべき点**:
- 無制限の`staticExec`（セキュリティリスク）

---

## 推奨アプローチの詳細

### 実装優先度

| Priority | Feature | Rationale |
|----------|---------|-----------|
| **P0** | `#[derive(Debug, Clone, PartialEq)]` | 最も需要が高い、即座に価値を提供 |
| **P1** | `comptime { ... }` 基礎 | Tagged Template Literalsの一般化 |
| **P1** | `builtin::type_info(T)` | 派生実装の基盤 |
| **P2** | `comptime` 変数・パラメータ | ジェネリクスの拡張 |
| **P2** | Controlled file I/O | WIT統合に必要 |
| **P3** | External generation | 代替手段として |
| **P4** | Wasmプロセッサプラグイン | ユーザー拡張性 |

### 段階的ロールアウト

#### Month 1-2: P0実装
- `#[derive(Debug, Clone)]` のコンパイラ組み込み実装
- `builtin::type_info()` 内部API
- E2Eテストで検証

#### Month 3-4: P1実装
- `comptime { ... }` ブロック
- Tagged Template Literalsとの統合
- コンパイル時関数実行エンジン

#### Month 5-6: P2実装
- `comptime` 変数・パラメータ
- Controlled file I/O (`builtin::read_text()`)
- ファイルハッシュ記録システム

#### Month 7+: P3-P4
- External generation tools support
- Wasmプロセッサプラグインシステム

---

## 具体的な使用例

### ケース1: JSON Serialization

**現状（手書き）**:
```wado
struct User {
    name: String,
    age: i32,
}

impl User {
    fn to_json(&self) -> String {
        return `{"name": "{self.name}", "age": {self.age}}`;
    }

    fn from_json(json: String) -> User {
        // 手動パース...
        panic("not implemented");
    }
}
```

**Option A（comptime）**:
```wado
#[derive(Serialize, Deserialize)]
struct User {
    name: String,
    age: i32,
}

// コンパイラがcomptimeで生成:
comptime {
    impl Serialize for User {
        fn serialize(&self) -> String {
            let mut json = "{";
            json += `"name": "{builtin::json_escape(self.name)}"`;
            json += `, "age": {self.age}`;
            json += "}";
            return json;
        }
    }
}
```

**Option C（ハイブリッド - Tier 1）**:
```wado
// 同じく #[derive] だが、段階的により多くのトレイトをサポート
#[derive(Debug, Clone, Serialize, Deserialize)]
struct User {
    name: String,
    age: i32,
}
```

### ケース2: WIT Component Generation

**現状（外部ツール）**:
```bash
wado-from-wit generate interface.wit > generated.wado
```

**Option C（ハイブリッド - Tier 2）**:
```wado
// Tier 2: Controlled file I/O
use {Component} from "core:component";

#[wit(import = "wasi:cli/environment@0.3.0")]
extern interface Environment {
    fn get_environment() -> Array<[String, String]>;
}

// コンパイル時に.witファイルを読み込み、型情報を生成
// 実装はTier 1のcomptimeで処理
```

### ケース3: Builder Pattern

**現状（手書き）**:
```wado
struct Config {
    host: String,
    port: i32,
    timeout: i32,
}

struct ConfigBuilder {
    host: Option<String>,
    port: Option<i32>,
    timeout: Option<i32>,
}

impl ConfigBuilder {
    fn new() -> ConfigBuilder { ... }
    fn host(&mut self, host: String) -> &mut ConfigBuilder { ... }
    fn port(&mut self, port: i32) -> &mut ConfigBuilder { ... }
    fn timeout(&mut self, timeout: i32) -> &mut ConfigBuilder { ... }
    fn build(&self) -> Config { ... }
}
```

**Option C（ハイブリッド - Tier 1）**:
```wado
#[derive(Builder)]
struct Config {
    host: String,
    port: i32,
    #[builder(default = 30)]
    timeout: i32,
}

// 使用例
let config = Config::builder()
    .host("localhost")
    .port(8080)
    .build();
```

---

## セキュリティとサンドボックス化

### Tier 1のセキュリティ

- **実行環境**: コンパイラプロセス内
- **I/O**: 一切なし
- **決定論性**: 保証される
- **リスク**: 最小（無限ループのみ）
- **対策**: 実行時間制限、スタック深度制限

### Tier 2のセキュリティ

- **実行環境**: コンパイラプロセス内
- **I/O**: ホワイトリスト形式のread-only
- **決定論性**: ファイルハッシュで保証
- **リスク**: 中程度（ファイルシステムアクセス）
- **対策**:
  - ファイル拡張子制限（.wit, .json, .toml）
  - パス制限（プロジェクトディレクトリ内のみ）
  - ファイルサイズ制限（例: 10MB）
  - ハッシュ記録・検証

### Tier 3のセキュリティ

- **実行環境**: 別プロセス
- **I/O**: 無制限
- **決定論性**: 保証されない
- **リスク**: 高（任意コード実行）
- **対策**:
  - 明示的な`//wado:generate`コメント必須
  - 生成コードはリポジトリにコミット
  - コードレビューで確認

---

## 開発ロードマップ

### Phase 1: 基盤整備（2-3ヶ月）

**目標**: 最も需要の高い機能を提供

**タスク**:
1. `builtin::type_info()` APIの設計・実装
2. `#[derive(Debug)]` の実装
3. `#[derive(Clone)]` の実装
4. `#[derive(PartialEq)]` の実装
5. E2Eテストの追加
6. ドキュメント作成

**成果物**:
- ユーザーは手書きのDebug/Clone実装から解放される
- 型情報イントロスペクションの基盤ができる

### Phase 2: comptime基礎（2-3ヶ月）

**目標**: コンパイル時実行の一般化

**タスク**:
1. `comptime { ... }` ブロックの実装
2. 純粋関数のコンパイル時実行エンジン
3. Tagged Template Literalsとの統合
4. `comptime` 変数の実装
5. エラーメッセージの改善

**成果物**:
- ユーザーは任意のコンパイル時計算が可能
- Tagged Template Literalsがより一般的なcomptimeの一部に

### Phase 3: 拡張派生（1-2ヶ月）

**目標**: より多くのトレイトをサポート

**タスク**:
1. `#[derive(Serialize)]` の実装
2. `#[derive(Deserialize)]` の実装
3. `#[derive(Builder)]` の実装
4. カスタム属性パラメータのサポート

**成果物**:
- JSON等のシリアライゼーションが自動化
- Builderパターンの自動生成

### Phase 4: Controlled I/O（1-2ヶ月）

**目標**: スキーマファイルの統合

**タスク**:
1. `builtin::read_text()` の実装
2. ファイルハッシュ記録システム
3. `.wit`ファイル統合
4. `.json`スキーマ統合

**成果物**:
- WITファイルから直接型生成
- 外部スキーマとの型安全な統合

### Phase 5: ツール・IDE統合（継続的）

**タスク**:
1. `wado dump --comptime` コマンド（生成コード表示）
2. VSCode拡張での生成コード表示
3. エラーメッセージの改善
4. デバッグサポート

---

## 代替案の比較

| Aspect | Option A (comptime) | Option B (Attributes) | Option C (Hybrid) |
|--------|---------------------|----------------------|-------------------|
| **学習曲線** | 低（1キーワード） | 中（属性システム） | 中（段階的学習） |
| **実装複雑度** | 高（インタープリタ） | 高（プロセッサAPI） | 高（複数Tier） |
| **柔軟性** | 高 | 中 | 最高 |
| **決定論性** | 高 | 中 | Tierによる |
| **セキュリティ** | 最高 | 高 | Tierによる |
| **Rust互換性** | 低 | 高 | 高 |
| **Zig互換性** | 高 | 低 | 中 |
| **IDE統合** | 中 | 高 | 高 |
| **段階的実装** | 難 | 中 | 易 |

---

## 結論

### 推奨: Option C（ハイブリッドアプローチ）

**理由**:

1. **段階的な実装が可能**: P0から順に価値を提供できる
2. **最大の柔軟性**: 用途に応じて適切なTierを選択
3. **セキュリティとパワーのバランス**: Tier分けで両立
4. **既存機能との整合性**: Tagged Template Literalsを自然に一般化
5. **エコシステム成長**: Tier 3で任意の拡張が可能

### 実装開始: Phase 1（P0）

**即座に着手すべきタスク**:

1. `builtin::type_info()` API設計
2. `#[derive(Debug, Clone, PartialEq)]` 実装
3. E2Eテスト作成
4. WEP作成（この提案を正式化）

**期待される効果**:

- ユーザーは即座にボイラープレート削減を体験
- ランタイムリフレクション不要でDebug/Clone実装
- 将来のcomptime機能の基盤となる型情報APIの確立

### 長期ビジョン

Wadoは以下の3つのTierで、安全性と柔軟性のバランスを取ります:

- **Tier 1**: 最も安全で高速、95%のケースをカバー
- **Tier 2**: 外部スキーマ統合、制御されたI/O
- **Tier 3**: 完全な柔軟性、明示的で可視的

この段階的アプローチにより、Wadoはランタイムリフレクションなしで、強力で安全なメタプログラミングを実現します。
