# Serde Implementation Plan for Wado

## Goal

Rust の serde ライブラリのような、型安全でゼロコストのシリアライゼーション/デシリアライゼーションシステムを Wado に実装する。

**重要**: `derive(Debug, Clone)` のような基本的なトレイト派生よりも、serde のようなシリアライゼーションが優先度高。

## Serde が必要とする機能

### 1. 型イントロスペクション

構造体のフィールド情報を取得:

```wado
struct User {
    name: String,
    age: i32,
    #[serde(rename = "email_address")]
    email: String,
}

// コンパイル時に以下の情報が必要:
// - フィールド名: ["name", "age", "email"]
// - フィールド型: [String, i32, String]
// - 属性情報: email フィールドには rename = "email_address"
```

### 2. コード生成

型情報から serialize/deserialize 実装を生成:

```wado
impl Serialize for User {
    fn serialize(&self) -> String {
        let mut json = "{";
        json += `"name": "{builtin::json_escape(self.name)}"`;
        json += `, "age": {self.age}`;
        json += `, "email_address": "{builtin::json_escape(self.email)}"`;
        json += "}";
        return json;
    }
}

impl Deserialize for User {
    fn deserialize(json: String) -> Result<User, String> {
        // JSON パース処理を生成
        ...
    }
}
```

### 3. 属性パラメータのサポート

フィールドやトレイトに属性を付与:

```wado
#[derive(Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
struct Config {
    #[serde(default)]
    max_connections: i32,

    #[serde(rename = "timeoutMs")]
    timeout: i32,

    #[serde(skip)]
    internal_state: i32,
}
```

## 実装アプローチの比較

### Option A: comptime + builtin::type_info()

**実装イメージ**:
```wado
#[derive(Serialize)]
struct User {
    name: String,
    age: i32,
}

// コンパイラが以下を生成:
comptime {
    let type_info = builtin::type_info(User);
    let mut code = "impl Serialize for User {\n";
    code += "  fn serialize(&self) -> String {\n";
    code += "    let mut json = \"{\";\n";

    for let i = 0; i < type_info.fields.len(); i += 1 {
        let field = type_info.fields[i];
        if i > 0 {
            code += "    json += \", \";\n";
        }

        // フィールド型に応じてシリアライズコードを生成
        if field.type == String {
            code += `    json += "\"{field.name}\": \\"" + builtin::json_escape(self.{field.name}) + "\\"";\n`;
        } else if is_integer(field.type) {
            code += `    json += "\"{field.name}\": " + self.{field.name}.to_string();\n`;
        }
        // ... 他の型
    }

    code += "    json += \"}\";\n";
    code += "    return json;\n";
    code += "  }\n";
    code += "}\n";

    builtin::emit_code(code);
}
```

**メリット**:
- 柔軟性が高い
- 複雑なロジックも記述可能
- デバッグしやすい（Wado のコードとして見える）

**デメリット**:
- コード生成ロジックが文字列ベース
- 型安全性が低い（生成されるコードが文字列）
- コンパイラ側の実装が複雑

### Option B: コンパイラ組み込みの derive マクロ

**実装イメージ**:
```rust
// コンパイラ内部（Rust で実装）
fn derive_serialize(type_info: &TypeInfo) -> Vec<Statement> {
    let mut statements = vec![];

    // JSON シリアライズ処理を AST として構築
    for field in &type_info.fields {
        let serialize_expr = match &field.ty {
            Type::String => quote! {
                json += format!("\"{}\": \"{}\"", field.name, self.#field.name);
            },
            Type::I32 => quote! {
                json += format!("\"{}\": {}", field.name, self.#field.name);
            },
            // ...
        };
        statements.push(serialize_expr);
    }

    statements
}
```

**メリット**:
- 型安全なコード生成（AST レベル）
- 高速（コンパイラ組み込み）
- エラーメッセージが良質

**デメリット**:
- ユーザーが拡張できない
- コンパイラの肥大化
- すべてのフォーマット（JSON, MessagePack, etc）をコンパイラに組み込む必要

### Option C: Wasm プロセッサプラグイン

**実装イメージ**:
```wado
// serde-wado/processor.wado (Wasm プラグイン)
use {TypeInfo, GeneratedCode} from "wado:compiler";

pub fn derive_serialize(type_info: TypeInfo) -> GeneratedCode {
    let mut code = GeneratedCode::new();

    code.add_impl(`Serialize`, type_info.name, || {
        code.add_method("serialize", ["&self"], "String", || {
            let mut body = "let mut json = \"{\";\n";

            for let i = 0; i < type_info.fields.len(); i += 1 {
                let field = type_info.fields[i];
                body += generate_field_serialization(field);
            }

            body += "json += \"}\";\nreturn json;\n";
            return body;
        });
    });

    return code;
}
```

**メリット**:
- ユーザーが拡張可能
- コンパイラから分離
- サンドボックス化（Wasm）

**デメリット**:
- Wasm プラグインシステムの実装が必要
- プロセッサ API の設計が複雑
- デバッグが難しい

## 推奨アプローチ: ハイブリッド

### Phase 1: コンパイラ組み込み（即座に価値提供）

**目標**: 最も一般的な JSON シリアライゼーションを即座にサポート

```wado
#[derive(Serialize, Deserialize)]
struct User {
    name: String,
    age: i32,
}

// コンパイラが自動生成:
// - to_json(&self) -> String
// - from_json(json: String) -> Result<User, String>
```

**実装**:
- コンパイラ内部で `derive(Serialize, Deserialize)` を処理
- JSON のみサポート（最も需要が高い）
- 基本的な属性: `rename`, `skip`, `default`

**スコープ**:
```wado
// サポートする型:
// - プリミティブ: i32, i64, f32, f64, bool, String
// - 配列: Array<T>
// - タプル: [T, U, V]
// - Option<T>
// - ネストした構造体

// サポートする属性:
#[serde(rename = "newName")]      // フィールド名変更
#[serde(skip)]                     // シリアライズをスキップ
#[serde(default)]                  // デシリアライズ時のデフォルト値
#[serde(rename_all = "camelCase")] // 全フィールド名変換
```

### Phase 2: comptime API の提供（拡張性）

**目標**: ユーザーが独自のシリアライザを実装可能に

```wado
// ユーザーが MessagePack シリアライザを実装
use {TypeInfo, FieldInfo} from "core:comptime";

pub fn derive_msgpack_serialize(comptime T: Type) {
    let info = builtin::type_info(T);

    impl MsgPackSerialize for T {
        fn to_msgpack(&self) -> Array<u8> {
            let mut buf = Array::<u8>::new();

            // フィールド数を書き込み
            buf.append(0x80 | info.fields.len() as u8);

            // 各フィールドをシリアライズ
            comptime for let field in info.fields {
                // キー（フィールド名）
                write_msgpack_string(&mut buf, field.name);

                // 値（フィールドの値）
                // comptime で型に応じた処理を生成
                if field.type == i32 {
                    write_msgpack_int(&mut buf, self.{field.name});
                } else if field.type == String {
                    write_msgpack_string(&mut buf, self.{field.name});
                }
                // ... 他の型
            }

            return buf;
        }
    }
}
```

**提供する API**:
```wado
// core:comptime モジュール

pub struct TypeInfo {
    pub name: String,
    pub kind: TypeKind,
    pub fields: Array<FieldInfo>,    // 構造体の場合
    pub variants: Array<VariantInfo>, // Variant の場合
}

pub struct FieldInfo {
    pub name: String,
    pub type: Type,
    pub attributes: Array<Attribute>,
}

pub variant TypeKind {
    Struct,
    Variant,
    Primitive,
}

pub struct Attribute {
    pub name: String,
    pub args: Array<[String, String]>,
}

// 型情報取得
pub fn type_info(comptime T: Type) -> TypeInfo;

// コード生成（高度な使用例）
pub fn emit_impl(
    trait_name: String,
    type_name: String,
    methods: Array<MethodDef>
);
```

### Phase 3: Wasm プロセッサ（将来）

ユーザーが完全に独立したプロセッサを配布可能に（将来的な拡張）。

## 具体的な実装例

### 例1: 基本的な JSON シリアライゼーション

**入力**:
```wado
#[derive(Serialize, Deserialize)]
struct User {
    name: String,
    age: i32,
}
```

**生成されるコード**:
```wado
impl Serialize for User {
    fn to_json(&self) -> String {
        let mut json = "{";
        json += `"name": "{builtin::json_escape(self.name)}"`;
        json += `, "age": {self.age}`;
        json += "}";
        return json;
    }
}

impl Deserialize for User {
    fn from_json(json: String) -> Result<User, String> {
        let parser = JsonParser::new(json);
        let obj = parser.parse_object()?;

        let name = obj.get_string("name")?;
        let age = obj.get_i32("age")?;

        return Result::<User, String>::Ok(User { name, age });
    }
}
```

### 例2: 属性付き

**入力**:
```wado
#[derive(Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
struct Config {
    max_connections: i32,

    #[serde(rename = "timeoutMs")]
    request_timeout: i32,

    #[serde(skip)]
    internal_cache: Array<String>,

    #[serde(default = "default_port")]
    port: i32,
}

fn default_port() -> i32 {
    return 8080;
}
```

**生成されるコード**:
```wado
impl Serialize for Config {
    fn to_json(&self) -> String {
        let mut json = "{";
        json += `"maxConnections": {self.max_connections}`;
        json += `, "timeoutMs": {self.request_timeout}`;
        // internal_cache は skip なので含まれない
        json += `, "port": {self.port}`;
        json += "}";
        return json;
    }
}

impl Deserialize for Config {
    fn from_json(json: String) -> Result<Config, String> {
        let parser = JsonParser::new(json);
        let obj = parser.parse_object()?;

        let max_connections = obj.get_i32("maxConnections")?;
        let request_timeout = obj.get_i32("timeoutMs")?;
        let port = obj.get_i32_or("port", default_port());

        return Result::<Config, String>::Ok(Config {
            max_connections,
            request_timeout,
            internal_cache: Array::<String>::new(),
            port,
        });
    }
}
```

### 例3: ネストした構造体

**入力**:
```wado
#[derive(Serialize, Deserialize)]
struct Address {
    street: String,
    city: String,
}

#[derive(Serialize, Deserialize)]
struct Person {
    name: String,
    address: Address,
    emails: Array<String>,
}
```

**生成されるコード**:
```wado
impl Serialize for Address {
    fn to_json(&self) -> String {
        let mut json = "{";
        json += `"street": "{builtin::json_escape(self.street)}"`;
        json += `, "city": "{builtin::json_escape(self.city)}"`;
        json += "}";
        return json;
    }
}

impl Serialize for Person {
    fn to_json(&self) -> String {
        let mut json = "{";
        json += `"name": "{builtin::json_escape(self.name)}"`;
        json += `, "address": {self.address.to_json()}`;  // ネストした構造体
        json += `, "emails": [`;
        for let i = 0; i < self.emails.len(); i += 1 {
            if i > 0 {
                json += ", ";
            }
            json += `"{builtin::json_escape(self.emails[i])}"`;
        }
        json += "]";
        json += "}";
        return json;
    }
}
```

## 必要な言語機能

### 1. 属性システムの拡張

**現状**: `#![no_prelude]`, `#[hidden]` などの限定的なサポート

**必要**: ユーザー定義属性の読み取り

```wado
// 属性定義（メタデータとして機能）
#[serde(rename = "userName")]
name: String,

// コンパイル時に読み取り
comptime {
    let field_info = builtin::type_info(User).fields[0];
    let attrs = field_info.attributes;

    for let attr in attrs {
        if attr.name == "serde" {
            for let [key, value] in attr.args {
                if key == "rename" {
                    println(`Rename to: {value}`);
                }
            }
        }
    }
}
```

### 2. 型イントロスペクション API

```wado
pub fn builtin::type_info(comptime T: Type) -> TypeInfo {
    // コンパイラが型情報を返す
}
```

**返すべき情報**:
- 型名
- 種類（Struct, Variant, Primitive）
- フィールド情報（名前、型、属性）
- メソッド情報（将来）

### 3. コード生成 API（オプション）

**簡易版**: コンパイラが自動生成（ユーザーは制御できない）

**拡張版**: ユーザーが制御可能
```wado
pub fn builtin::emit_impl(
    trait_name: String,
    type_name: String,
    methods: Array<MethodDef>
);
```

## 実装ロードマップ

### Phase 1: 属性システム（1-2週間）

**タスク**:
1. 属性パーサーの拡張（`#[name(key = "value")]`）
2. 属性情報の AST への保存
3. 属性情報の取得 API

**成果物**:
- ユーザー定義属性が構文としてパース可能
- エラーにならない（無視される）

### Phase 2: 型イントロスペクション API（1-2週間）

**タスク**:
1. `builtin::type_info()` の設計
2. TypeInfo 構造体の定義
3. コンパイラ内部で型情報を収集
4. 属性情報を TypeInfo に含める

**成果物**:
- `comptime` で型情報を取得可能
- フィールド名、型、属性が取得できる

### Phase 3: JSON Serialize 実装（2-3週間）

**タスク**:
1. `#[derive(Serialize)]` のコンパイラ組み込み実装
2. プリミティブ型のサポート
3. 構造体のサポート
4. 配列・タプルのサポート
5. Option のサポート
6. ネストした構造体のサポート

**成果物**:
- `to_json()` メソッドが自動生成される

### Phase 4: JSON Deserialize 実装（2-3週間）

**タスク**:
1. JSON パーサーの実装（stdlib）
2. `#[derive(Deserialize)]` の実装
3. エラーハンドリング
4. `default` 属性のサポート

**成果物**:
- `from_json()` メソッドが自動生成される

### Phase 5: 属性のサポート（1-2週間）

**タスク**:
1. `rename` 属性
2. `skip` 属性
3. `default` 属性
4. `rename_all` 属性

### Phase 6: comptime API 公開（2-3週間）

**タスク**:
1. `builtin::type_info()` の公開
2. `core:comptime` モジュールの作成
3. ドキュメント作成
4. 例: MessagePack シリアライザの実装

**成果物**:
- ユーザーが独自のシリアライザを実装可能

## 他のフォーマットへの拡張

### MessagePack

```wado
#[derive(MsgPackSerialize, MsgPackDeserialize)]
struct Data {
    value: i32,
}
```

### Protocol Buffers

```wado
#[derive(ProtoSerialize, ProtoDeserialize)]
#[proto(file = "schema.proto", message = "Data")]
struct Data {
    value: i32,
}
```

### TOML, YAML, etc.

同様のパターンで実装可能。

## まとめ

### 優先度の見直し

| 優先度 | 機能 | 理由 |
|--------|------|------|
| **P0** | 属性システム拡張 | serde の基盤 |
| **P0** | `builtin::type_info()` | 型情報取得の基盤 |
| **P0** | `#[derive(Serialize)]` for JSON | 最も需要が高い |
| **P1** | `#[derive(Deserialize)]` for JSON | Serialize とセット |
| **P1** | 属性サポート（rename, skip, default） | 実用性を高める |
| **P2** | comptime API 公開 | ユーザー拡張性 |
| **P3** | `#[derive(Debug, Clone)]` | 基本的なトレイト派生 |
| **P4** | Wasm プロセッサプラグイン | 将来的な拡張性 |

### 次のステップ

1. **WEP 作成**: serde 実装の正式な仕様
2. **Prototype**: 属性システムの拡張
3. **Prototype**: `builtin::type_info()` の実装
4. **E2E テスト**: JSON シリアライゼーションのテストケース
