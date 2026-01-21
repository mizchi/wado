# Compile-Time Code Generation Across Languages

A comprehensive survey of approaches to compile-time code generation that eliminate runtime reflection overhead while providing compile-time guarantees.

## Table of Contents

- [Rust](#rust)
- [Java](#java)
- [Go](#go)
- [Zig](#zig)
- [C#](#c)
- [Kotlin](#kotlin)
- [Swift](#swift)
- [Scala](#scala)
- [D](#d)
- [Nim](#nim)
- [TypeScript](#typescript)
- [Haskell](#haskell)
- [Comparative Analysis](#comparative-analysis)

---

## Rust

### How It Works

Rust provides three primary mechanisms for compile-time code generation:

1. **Procedural Macros**: Functions that take a token stream as input and produce a token stream as output
2. **Derive Macros**: Automatically implement traits for structs/enums using `#[derive(Trait)]`
3. **Build Scripts (build.rs)**: Code generation that runs before compilation

#### Procedural Macros

```rust
// Macro definition (in separate crate)
#[proc_macro]
pub fn my_macro(input: TokenStream) -> TokenStream {
    // Parse input, manipulate AST, generate code
}

// Usage
my_macro!(/* input */);
```

#### Derive Macros

```rust
// Macro definition
#[proc_macro_derive(MyTrait)]
pub fn derive_my_trait(input: TokenStream) -> TokenStream {
    // Generate trait implementation
}

// Usage
#[derive(MyTrait)]
struct MyStruct { }
```

#### Build Scripts

```rust
// build.rs
fn main() {
    // Generate code files
    println!("cargo:rerun-if-changed=schema.proto");
}
```

### When Code Generation Happens

- **Procedural macros**: During compilation, after parsing but before type checking
- **Build scripts**: Before compilation begins (part of the build process)
- Macros run in separate process from compiler for isolation

### Capabilities

- **AST manipulation**: Full access to syntax tree via `syn` crate
- **Type introspection**: Can inspect struct fields, enum variants, attributes
- **Code generation**: Generate arbitrary Rust code as token streams
- **External resources**: Build scripts can read files, make network requests
- **Conditional compilation**: Can inspect cfg attributes and generate platform-specific code

### Sandboxing/Safety

**Strong sandboxing**:
- Procedural macros run in separate process
- Cannot access arbitrary files (only via build scripts)
- No network access from proc macros
- Build scripts are opt-in and clearly marked
- Cargo shows warnings when running build scripts from new dependencies
- Limited to generating code (cannot execute arbitrary operations at compile time)

**Safety mechanisms**:
- Type checking happens after macro expansion
- Compiler verifies generated code
- Macro errors show clear error messages
- Can use `cargo expand` to see generated code

### User Experience

**Pros**:
- Excellent error messages with span information
- `cargo expand` shows macro output
- Strong ecosystem (`syn`, `quote`, `proc-macro2`)
- IDE support for navigation (varying quality)
- Procedural macros are explicit (visible in code)

**Cons**:
- Macros must be in separate crate (cargo limitation)
- Compilation time overhead
- Debugging macro code is challenging
- IDE support for macro expansion is incomplete
- Build scripts can be opaque (unclear what they generate)

### Key Trade-offs

**Pros**:
- Zero runtime overhead
- Type-safe generated code
- Extensible without modifying compiler
- Can generate complex implementations (serde, diesel)
- Strong guarantees about correctness

**Cons**:
- Slower compilation
- Complex macro code
- Separate crate requirement
- Learning curve for macro development
- Debugging difficulty

### Notable Examples

- **serde**: Serialization/deserialization derive macros
- **diesel**: Database ORM with compile-time query validation
- **tokio**: Async runtime macros
- **prost**: Protocol buffers code generation (build.rs)

---

## Java

### How It Works

**Annotation Processors (JSR 269)** are Java's compile-time code generation mechanism:

```java
@SupportedAnnotationTypes("com.example.MyAnnotation")
@SupportedSourceVersion(SourceVersion.RELEASE_11)
public class MyProcessor extends AbstractProcessor {
    @Override
    public boolean process(Set<? extends TypeElement> annotations,
                          RoundEnvironment roundEnv) {
        // Inspect annotated elements
        // Generate new source files
        return true;
    }
}
```

### When Code Generation Happens

- During compilation, in multiple rounds
- Processor sees annotations and can generate new files
- Generated files are compiled in subsequent rounds
- Continues until no new files are generated (fixed-point iteration)

### Capabilities

- **Read-only AST access**: Can inspect existing code via Element API
- **Generate new files**: Can create new Java source or class files
- **Type introspection**: Full access to type information
- **Validation**: Can emit errors/warnings
- **Cannot modify existing code**: Only add new files

### Sandboxing/Safety

**Moderate sandboxing**:
- Processors run in same JVM as compiler
- Cannot modify existing source files (read-only)
- Can access file system through Filer API
- No explicit security restrictions
- Trust-based model (processors are part of build dependencies)

**Safety mechanisms**:
- Generated code is still type-checked
- Errors in processor stop compilation
- Processor must be explicitly enabled
- Round-based processing prevents infinite loops

### User Experience

**Pros**:
- Integrated with javac (no separate tools)
- Well-documented API
- Can emit compile errors with location information
- Generated code is debuggable
- IDE support (varying quality)

**Cons**:
- Read-only access to AST (cannot modify existing code)
- Debugging processors is difficult
- IDEs may not pick up generated code immediately
- Need to configure annotation processor path
- Error messages can be cryptic

### Key Trade-offs

**Pros**:
- Zero runtime overhead
- Type-safe code generation
- Validation at compile time
- Well-established ecosystem
- Cannot accidentally break existing code

**Cons**:
- Cannot modify existing code (limitation)
- Slow compilation with complex processors
- Multiple compilation rounds add overhead
- Generated code not always visible in IDE
- Processor development has learning curve

### Notable Examples

- **Lombok**: Generates getters, setters, builders (uses internal APIs to modify AST)
- **Dagger**: Dependency injection code generation
- **AutoValue**: Value class generation
- **MapStruct**: Type-safe bean mapping
- **Immutables**: Immutable value object generation

**Note**: Lombok is controversial because it uses internal compiler APIs to modify existing code, going beyond standard annotation processing.

---

## Go

### How It Works

Go uses **explicit code generation** via the `go generate` command:

```go
//go:generate go run generator.go
//go:generate stringer -type=Status

package mypackage

type Status int
```

- Developers write code generators as normal Go programs
- `//go:generate` comments mark what to run
- Generators output `.go` files checked into version control

### When Code Generation Happens

- **Explicitly**: Developer runs `go generate`
- **Before compilation**: Generated files must exist before `go build`
- **Not automatic**: Requires manual invocation or build script integration
- **Generated files are committed**: Part of source code, reviewed in PRs

### Capabilities

- **Arbitrary code execution**: Generators are normal programs
- **No AST access built-in**: Must use `go/ast` package
- **External tools**: Can run any program (shell scripts, binaries)
- **File I/O**: Read config files, templates, schemas
- **Text-based**: Often uses text/template or code generation libraries

### Sandboxing/Safety

**No sandboxing**:
- Generators run with full user permissions
- Can access file system, network
- Can execute arbitrary code
- Trust-based model entirely

**Safety mechanisms**:
- Generated code is version controlled (visible in code review)
- Generators are explicit in `//go:generate` comments
- Standard Go compilation verifies generated code
- Community convention: keep generators deterministic

### User Experience

**Pros**:
- Simple model (just run a program)
- Full flexibility (can use any tool)
- Generated code is visible and reviewable
- Easy to debug (it's just Go code)
- No magic (explicit generation)

**Cons**:
- Must remember to run `go generate`
- Generated code clutters repository
- Merge conflicts in generated code
- No IDE integration for triggering generation
- Can forget to commit generated files

### Key Trade-offs

**Pros**:
- Extremely flexible
- Uses standard Go tools
- Generated code is transparent
- No special compiler support needed
- Easy to understand and debug

**Cons**:
- Manual process (easy to forget)
- Generated code in version control
- No compile-time guarantees (generator must be run)
- Boilerplate in comments
- No standardization of generator format

### Notable Examples

- **stringer**: Generate String() methods for enums
- **mockgen**: Generate mocks for testing
- **protoc-gen-go**: Protocol buffers
- **Wire**: Dependency injection code generation
- **sqlc**: Type-safe SQL code generation

---

## Zig

### How It Works

**comptime** is Zig's compile-time execution mechanism - any code can run at compile time:

```zig
fn fibonacci(n: u32) u32 {
    if (n <= 1) return n;
    return fibonacci(n - 1) + fibonacci(n - 2);
}

const fib10 = comptime fibonacci(10); // Computed at compile time

fn max(comptime T: type) type {
    return struct {
        fn calculate(a: T, b: T) T {
            return if (a > b) a else b;
        }
    };
}
```

Key features:
- **comptime parameters**: Force compile-time evaluation
- **Type as first-class value**: `type` is a value you can pass/return
- **Compile-time function execution**: Same code runs at compile time or runtime
- **Inline assembly**: Can be generated at compile time

### When Code Generation Happens

- During compilation, when evaluating `comptime` expressions
- Before code generation phase
- Lazy evaluation (only when needed)
- Deterministic and reproducible

### Capabilities

- **Full language at compile time**: Entire Zig language available
- **Type generation**: Create types at compile time
- **Code generation**: Generate functions, structs, etc.
- **Type introspection**: @TypeOf, @hasField, @fieldType, etc.
- **Generic programming**: Via compile-time parameters
- **Reflection**: @typeInfo provides complete type information

### Sandboxing/Safety

**Strong sandboxing**:
- No file I/O at compile time (by design)
- No network access
- No arbitrary syscalls
- Cannot import external code at compile time
- Deterministic execution (same input → same output)
- Terminates or compile error (no infinite loops shipped)

**Safety mechanisms**:
- Compile-time errors are clear
- Stack overflow detection
- Unreachable code detection
- Type safety enforced

### User Experience

**Pros**:
- Single language for compile time and runtime
- No separate macro system to learn
- Excellent error messages
- Debuggable (compile-time execution shows trace)
- No magic (it's just Zig code)
- Very fast compilation
- IDE support (code is just Zig)

**Cons**:
- Need to understand comptime keyword
- Can be confusing when code runs at compile time vs runtime
- Limited by no I/O (can't read external files)
- Complex types can be hard to understand

### Key Trade-offs

**Pros**:
- Unified language (no separate macro language)
- Type-safe metaprogramming
- Fast compilation
- No runtime overhead
- Deterministic and reproducible
- Zero cost abstractions

**Cons**:
- No file I/O at compile time (intentional limitation)
- Learning curve for comptime
- Complex type expressions can be hard to read
- Compile-time errors can be verbose for deep recursion

### Notable Examples

- **std.ArrayList**: Generic array implementation
- **std.HashMap**: Generic hash map with compile-time parameters
- **JSON parsing**: Generic JSON parser for any struct
- **Printf**: Type-safe format strings checked at compile time
- **Testing framework**: Automatically finds test functions

---

## C#

### How It Works

**Source Generators** (C# 9.0+) are the modern compile-time code generation mechanism:

```csharp
[Generator]
public class MySourceGenerator : ISourceGenerator
{
    public void Initialize(GeneratorInitializationContext context)
    {
        // Register for callbacks
    }

    public void Execute(GeneratorExecutionContext context)
    {
        // Inspect compilation
        // Generate source code
        context.AddSource("GeneratedCode.g.cs", sourceText);
    }
}
```

**Incremental generators** (improved version):

```csharp
[Generator]
public class MyIncrementalGenerator : IIncrementalGenerator
{
    public void Initialize(IncrementalGeneratorInitializationContext context)
    {
        // Pipeline-based approach
        var provider = context.SyntaxProvider
            .CreateSyntaxProvider(predicate, transform)
            .Where(...)
            .Select(...);

        context.RegisterSourceOutput(provider, GenerateCode);
    }
}
```

### When Code Generation Happens

- During compilation, after parsing
- Incremental (caches results between compilations)
- Runs before semantic analysis of generated code
- Can trigger multiple passes

### Capabilities

- **Read-only Roslyn access**: Full access to syntax trees and semantic model
- **Add new files**: Can add partial classes, new types
- **Type introspection**: Complete type information via Roslyn
- **Attribute inspection**: Can read attributes and their values
- **Cannot modify existing code**: Only additive
- **Incremental compilation**: Can cache results

### Sandboxing/Safety

**Strong sandboxing**:
- Runs in separate AppDomain or process
- No file I/O (except additional files via context)
- No network access
- Cannot modify existing source
- Limited to generating code

**Safety mechanisms**:
- Generated code is type-checked by compiler
- Analyzer diagnostics for generator issues
- Incremental execution prevents performance issues
- Deterministic execution required

### User Experience

**Pros**:
- Excellent Visual Studio integration
- Can see generated code in IDE (under Dependencies → Analyzers)
- Strong typing via Roslyn APIs
- Incremental compilation is fast
- Good debugging support
- Clear error messages

**Cons**:
- Complex Roslyn API
- Debugging generators requires special setup
- Generated code sometimes not visible until rebuild
- Incremental generators have learning curve
- Must be deterministic (challenging with complex logic)

### Key Trade-offs

**Pros**:
- Zero runtime overhead
- Type-safe code generation
- Excellent IDE integration
- Incremental compilation
- Cannot break existing code
- First-class tooling support

**Cons**:
- Roslyn API complexity
- Must be deterministic (limitation)
- Cannot modify existing code
- Slower compilation with many generators
- Debugging difficulty

### Notable Examples

- **System.Text.Json**: JSON serialization code generation
- **AutoMapper**: Object mapping code generation
- **StronglyTypedId**: Type-safe ID wrappers
- **Blazor**: Component code generation
- **gRPC**: Service stub generation

---

## Kotlin

### How It Works

**KSP (Kotlin Symbol Processing)** is Kotlin's compile-time code generation API:

```kotlin
class MyProcessor : SymbolProcessor {
    override fun process(resolver: Resolver): List<KSAnnotated> {
        // Find annotated symbols
        val symbols = resolver.getSymbolsWithAnnotation("com.example.MyAnnotation")

        // Generate code
        symbols.forEach { symbol ->
            val file = codeGenerator.createNewFile(...)
            file.write(generatedCode)
        }

        return emptyList()
    }
}
```

KSP replaces the older **kapt** (Kotlin Annotation Processing Tool) which used Java's annotation processing.

### When Code Generation Happens

- During Kotlin compilation, before code generation
- Runs after parsing and type resolution
- Multiple rounds (like Java annotation processing)
- Incremental processing supported

### Capabilities

- **Read-only AST access**: Via Kotlin Symbol Processing API
- **Type introspection**: Full access to Kotlin type system
- **Generate new files**: Kotlin or Java source files
- **Cross-language**: Can process both Kotlin and Java
- **Annotation inspection**: Read annotations and their arguments
- **Cannot modify existing code**: Only additive

### Sandboxing/Safety

**Moderate sandboxing**:
- Runs in same process as compiler
- Limited file I/O (via CodeGenerator API)
- Cannot modify existing sources
- No network access by convention

**Safety mechanisms**:
- Generated code is type-checked
- Processor errors stop compilation
- Incremental processing prevents redundant work
- Clear separation between processor and compiler

### User Experience

**Pros**:
- Faster than kapt (up to 2x)
- Kotlin-native API (not Java-based)
- Good IDE integration (IntelliJ)
- Incremental processing
- Better error messages than kapt
- Can generate Kotlin-specific code

**Cons**:
- Smaller ecosystem than kapt
- Migration from kapt required
- Debugging processors is challenging
- Generated code visibility varies by IDE
- Learning curve for API

### Key Trade-offs

**Pros**:
- Much faster than kapt
- Native Kotlin support
- Zero runtime overhead
- Type-safe generation
- Incremental compilation
- Cannot break existing code

**Cons**:
- Newer (less mature than kapt)
- Cannot modify existing code
- Compilation overhead
- Complex API
- Ecosystem still growing

### Notable Examples

- **Room**: Database ORM (migrating from kapt to KSP)
- **Moshi**: JSON serialization
- **Lyricist**: Internationalization code generation
- **Ktorfit**: HTTP client generation
- **Koin**: Dependency injection code generation

---

## Swift

### How It Works

**Swift Macros** (Swift 5.9+) are the compile-time code generation mechanism:

```swift
// Macro definition
@freestanding(expression)
public macro stringify<T>(_ value: T) -> (T, String) =
    #externalMacro(module: "MyMacros", type: "StringifyMacro")

// Macro implementation (in separate module)
public struct StringifyMacro: ExpressionMacro {
    public static func expansion(
        of node: some FreestandingMacroExpansionSyntax,
        in context: some MacroExpansionContext
    ) -> ExprSyntax {
        // Generate code
        return "(\(argument), \(literal: argument.description))"
    }
}

// Usage
let result = #stringify(1 + 2)  // (3, "1 + 2")
```

**Macro types**:
- **Freestanding macros**: `#macroName(...)` - expand to expressions or declarations
- **Attached macros**: `@MacroName` - attached to declarations (like attributes)

### When Code Generation Happens

- During compilation, after parsing
- Macro expansion happens before type checking
- Runs in separate process (sandboxed)
- Deterministic expansion

### Capabilities

- **Syntax tree manipulation**: Via SwiftSyntax library
- **Expression macros**: Generate expressions
- **Declaration macros**: Generate new declarations
- **Accessor macros**: Add accessors to properties
- **Member macros**: Add members to types
- **Peer macros**: Add peers to declarations
- **Conformance macros**: Add protocol conformances

### Sandboxing/Safety

**Strong sandboxing**:
- Macros run in separate sandbox process
- No file I/O
- No network access
- Cannot execute arbitrary code
- Limited to syntax tree transformations
- Compiler plugin architecture

**Safety mechanisms**:
- Generated code is type-checked
- Macro expansion is visible (`#if DEBUG`)
- Can expand macros in IDE to see result
- Clear error messages with fix-its
- Deterministic expansion required

### User Experience

**Pros**:
- Excellent Xcode integration
- Can expand macros inline to see result
- Type-safe via SwiftSyntax
- Clear syntax (`#macro` vs `@attached`)
- Good error messages
- Debugging support

**Cons**:
- Relatively new (Swift 5.9+)
- Separate module for macro implementation required
- SwiftSyntax learning curve
- Limited ecosystem (still growing)
- Must use SwiftPM for macros

### Key Trade-offs

**Pros**:
- Zero runtime overhead
- Type-safe expansion
- Great IDE integration
- Strong sandboxing
- Clear and explicit syntax
- Cannot break existing code accidentally

**Cons**:
- New feature (less mature)
- Separate module requirement
- Compilation overhead
- SwiftSyntax complexity
- Limited to syntax transformations

### Notable Examples

- **Swift standard library**: Uses macros internally
- **AsyncSequence**: Generates async sequence implementations
- **CasePathable**: Generates key paths for enum cases
- **ObservationMacro**: SwiftUI observation system
- **Various community libraries**: Still emerging

---

## Scala

### How It Works

Scala has evolved through multiple macro systems:

**Scala 2 Macros** (deprecated):
```scala
import scala.language.experimental.macros
import scala.reflect.macros.blackbox

def debug(param: Any): Unit = macro debugImpl

def debugImpl(c: blackbox.Context)(param: c.Tree): c.Tree = {
  import c.universe._
  q"""println(${param.toString} + " = " + $param)"""
}
```

**Scala 3 Macros** (current):
```scala
import scala.quoted._

inline def debug(inline expr: Any): Unit =
  ${ debugImpl('expr) }

def debugImpl(expr: Expr[Any])(using Quotes): Expr[Unit] = {
  import quotes.reflect._
  val code = expr.asTerm.show
  '{ println(s"$code = ${$expr}") }
}
```

### When Code Generation Happens

- **Scala 2**: During compilation, after type checking
- **Scala 3**: Inline expansion during compilation
- Multi-stage compilation (macros compiled first)
- Expansion before or during type checking (depending on macro type)

### Capabilities

**Scala 2**:
- **Full AST access**: Via reflection API
- **Type inspection**: Complete type information
- **Code generation**: Via quasiquotes
- **Whitebox vs Blackbox**: Can affect or hide type inference

**Scala 3**:
- **Quoted expressions**: Type-safe code representation
- **Splice operator**: Insert code at compile time
- **Pattern matching**: On quoted code
- **Inline**: Force compile-time evaluation
- **Type introspection**: Via scala.compiletime package

### Sandboxing/Safety

**Moderate sandboxing**:
- Runs in compiler JVM
- No explicit file I/O restrictions
- Can execute arbitrary Scala code
- Trust-based model

**Safety mechanisms**:
- Type checking after expansion
- Staged compilation (macros separate)
- Scala 3 macros are more restricted than Scala 2
- Clear error messages

### User Experience

**Scala 2 Macros**:

**Pros**:
- Powerful and flexible
- Full AST manipulation
- Good for complex metaprogramming

**Cons**:
- Complex reflection API
- Poor error messages
- Debugging is very difficult
- IDE support limited
- Compilation overhead

**Scala 3 Macros**:

**Pros**:
- Type-safe with quotes/splices
- Better error messages
- Simpler mental model
- Inline semantics clear
- IDE support improving

**Cons**:
- Still learning curve
- Less powerful than Scala 2 (intentionally)
- Ecosystem migrating
- Documentation still evolving

### Key Trade-offs

**Pros**:
- Zero runtime overhead
- Powerful metaprogramming
- Type-safe code generation (Scala 3)
- Can express complex abstractions
- Inline functions are fast

**Cons**:
- Complex API (especially Scala 2)
- Slow compilation
- Debugging difficulty
- IDE support challenges
- Learning curve steep

### Notable Examples

- **Circe**: JSON serialization (Scala 2 macros)
- **Shapeless**: Generic programming library
- **Magnolia**: Macro-based derivation
- **Scala 3 derives**: Built-in derivation
- **Compile-time ops**: Type-level programming

---

## D

### How It Works

D provides **Compile-Time Function Execution (CTFE)** and **mixins**:

**CTFE** - Execute any function at compile time:
```d
int factorial(int n) {
    if (n <= 1) return 1;
    return n * factorial(n - 1);
}

enum fact10 = factorial(10);  // Computed at compile time
```

**String Mixins** - Compile string as code:
```d
mixin("int x = 5;");  // Injects: int x = 5;

string generateProperty(string name, string type) {
    return type ~ " _" ~ name ~ ";" ~
           type ~ " get" ~ name ~ "() { return _" ~ name ~ "; }";
}

mixin(generateProperty("age", "int"));
```

**Template Mixins** - Reusable code blocks:
```d
mixin template PropertyImpl(T, string name) {
    T _value;
    T get() { return _value; }
    void set(T v) { _value = v; }
}

struct Point {
    mixin PropertyImpl!(int, "x");
    mixin PropertyImpl!(int, "y");
}
```

**Traits and Type Introspection**:
```d
import std.traits;

void printInfo(T)() {
    static if (is(T == struct)) {
        pragma(msg, "Struct with fields:");
        foreach (member; __traits(allMembers, T)) {
            pragma(msg, "  ", member);
        }
    }
}
```

### When Code Generation Happens

- During compilation, on-demand
- CTFE runs when const/enum expressions need evaluation
- Mixins expand during parsing/semantic analysis
- Lazy evaluation (only when needed)

### Capabilities

- **Full D language at compile time**: Any pure function can run via CTFE
- **String mixins**: Generate code from strings
- **Template mixins**: Parameterized code blocks
- **Type introspection**: __traits, is expressions, std.traits
- **Compile-time I/O**: import() expression reads files at compile time
- **Static if/foreach**: Conditional compilation
- **Version/debug blocks**: Conditional compilation

### Sandboxing/Safety

**Limited sandboxing**:
- CTFE functions can only do computation (no I/O except import())
- import() reads files but is limited to predefined paths
- String mixins are powerful but can be dangerous
- No network access
- Template system is Turing-complete

**Safety mechanisms**:
- CTFE has execution limits (prevents infinite loops)
- import() paths are restricted
- Generated code is type-checked
- Errors show location in generated code

### User Experience

**Pros**:
- Same language for compile time and runtime
- Very powerful (Turing-complete templates)
- Fast compilation (compared to C++)
- import() enables reading external files
- String mixins are extremely flexible
- Excellent error messages

**Cons**:
- String mixins can be hard to debug
- Template error messages can be cryptic
- Easy to write unmaintainable code
- import() can make builds non-reproducible
- Learning curve for template metaprogramming

### Key Trade-offs

**Pros**:
- Extremely powerful and flexible
- Zero runtime overhead
- Can read external files at compile time
- Full language available at compile time
- Fast metaprogramming

**Cons**:
- String mixins are untyped until expanded
- Can write very complex, hard-to-understand code
- import() breaks reproducibility
- Template bloat (code size)
- Debugging generated code is hard

### Notable Examples

- **vibe.d**: Web framework with compile-time templates
- **Pegged**: Parser generator using CTFE
- **std.algorithm**: Heavy use of templates and CTFE
- **Serialization**: Generate serializers at compile time
- **ORM libraries**: Generate database access code

---

## Nim

### How It Works

**Nim Macros** operate on the AST directly:

```nim
import macros

macro debug(expr: untyped): untyped =
  let exprStr = expr.toStrLit
  result = quote do:
    echo `exprStr`, " = ", `expr`

debug(2 + 2)  # Prints: 2 + 2 = 4
```

**Compile-time execution**:
```nim
proc factorial(n: int): int =
  if n <= 1: 1
  else: n * factorial(n - 1)

const fact10 = factorial(10)  # Computed at compile time
```

**Template metaprogramming**:
```nim
template withLock(lock: Lock, body: untyped) =
  lock.acquire()
  try:
    body
  finally:
    lock.release()

# Usage
withLock(myLock):
  # critical section
  doSomething()
```

**Static blocks**:
```nim
static:
  echo "This runs at compile time"
  # Can execute any Nim code
```

### When Code Generation Happens

- **Macros**: During compilation, after parsing
- **Templates**: Inline expansion (hygienic)
- **Static blocks**: Execute at compile time
- Multi-pass compilation (macros run early)

### Capabilities

- **AST manipulation**: Full access to NimNode AST
- **Code generation**: Via quote do or manual AST construction
- **Type introspection**: typetraits module, generic constraints
- **Compile-time execution**: Any code in static blocks or const
- **File I/O at compile time**: staticRead, slurp
- **External process execution**: staticExec

### Sandboxing/Safety

**Limited sandboxing**:
- Macros run in compiler process
- Can read files via staticRead
- Can execute shell commands via staticExec
- Full access to file system
- Trust-based model

**Safety mechanisms**:
- Generated code is type-checked
- Macro errors show stack traces
- Can use expandMacros pragma to see output
- Hygienic templates prevent variable capture

### User Experience

**Pros**:
- Very powerful and flexible
- Same language for macros and regular code
- Can read files at compile time
- Good error messages
- expandMacros shows generated code
- Template system is clean

**Cons**:
- Macros can be hard to debug
- AST construction can be verbose
- staticExec makes builds non-reproducible
- Learning curve for macro API
- IDE support varies

### Key Trade-offs

**Pros**:
- Extremely flexible
- Zero runtime overhead
- Can read external files
- Full language at compile time
- Clean template syntax
- Can execute external programs

**Cons**:
- Security concerns (arbitrary file/process access)
- Reproducibility issues
- Macro debugging difficulty
- Can write very complex code
- Compilation time overhead

### Notable Examples

- **Karax**: Web framework with compile-time HTML
- **Jester**: Web framework with routing DSL
- **nimble**: Package manager uses compile-time execution
- **Test frameworks**: Auto-discover tests with macros
- **Async/await**: Implemented via macros

---

## TypeScript

### How It Works

**TypeScript Transformer Plugins** allow AST transformation:

```typescript
// Custom transformer
import ts from 'typescript';

export default function(program: ts.Program): ts.TransformerFactory<ts.SourceFile> {
  return (context: ts.TransformationContext) => {
    return (sourceFile: ts.SourceFile) => {
      const visitor: ts.Visitor = (node: ts.Node): ts.Node => {
        // Transform AST nodes
        if (ts.isCallExpression(node)) {
          // Modify call expressions
        }
        return ts.visitEachChild(node, visitor, context);
      };
      return ts.visitNode(sourceFile, visitor);
    };
  };
}
```

**Integration**:
- Via ttypescript (TypeScript fork)
- Via ts-patch
- Via webpack/rollup loaders
- **Not officially supported by TypeScript**

### When Code Generation Happens

- During TypeScript compilation
- After parsing, before type checking (or after, depending on plugin)
- Before JavaScript emission

### Capabilities

- **AST transformation**: Full access to TypeScript AST
- **Type information**: Can access type checker (if after type check)
- **Code generation**: Transform or generate new nodes
- **Limited to TypeScript AST**: Cannot affect JavaScript runtime

### Sandboxing/Safety

**No sandboxing**:
- Transformers run in Node.js process
- Full file system access
- Can execute arbitrary code
- Trust-based model entirely

**Safety mechanisms**:
- None (unofficial feature)
- Errors can be cryptic
- Debugging is difficult
- No official support or guarantees

### User Experience

**Pros**:
- Powerful for specialized use cases
- Can implement advanced features
- Works with existing TypeScript

**Cons**:
- **Not officially supported**
- Complex setup (requires ts-patch or ttypescript)
- Breaking changes in TypeScript updates
- Poor IDE support
- Debugging is very hard
- Documentation is scarce
- No standardization

### Key Trade-offs

**Pros**:
- Can extend TypeScript without forking
- Access to type information
- Can implement missing features

**Cons**:
- Unofficial and unsupported
- Fragile (breaks on TypeScript updates)
- Poor tooling
- Security concerns
- Steep learning curve
- Limited ecosystem

### Notable Examples

- **ts-nameof**: Generates string literals of variable names
- **ts-transformer-keys**: Generates object keys at compile time
- **typescript-is**: Runtime type validation generation
- **Various experimental projects**: Most are unmaintained

**Note**: TypeScript team prefers to **not** have a macro system, focusing on type system expressiveness instead.

---

## Haskell

### How It Works

**Template Haskell (TH)** provides compile-time metaprogramming:

```haskell
{-# LANGUAGE TemplateHaskell #-}
import Language.Haskell.TH

-- Generate a simple function
makeToString :: Name -> Q [Dec]
makeToString typeName = do
  let funName = mkName $ "to" ++ nameBase typeName ++ "String"
  [d| $(varP funName) x = $(stringE (nameBase typeName)) ++ show x |]

-- Usage
$(makeToString ''Int)  -- Generates: toIntString x = "Int" ++ show x
```

**Quasi-quoters** for embedded DSLs:
```haskell
{-# LANGUAGE QuasiQuotes #-}

-- Define a quasi-quoter
expr :: QuasiQuoter
expr = QuasiQuoter { quoteExp = parseExpr, ... }

-- Usage
result = [expr| 2 + 2 * 3 |]  -- Parsed at compile time
```

**Deriving mechanism**:
```haskell
{-# LANGUAGE DeriveLift #-}
data Person = Person { name :: String, age :: Int }
  deriving (Eq, Show, Lift)  -- Lift for Template Haskell
```

### When Code Generation Happens

- During compilation, in stage-restricted manner
- TH code runs after type checking of TH itself
- Generated code is type-checked in subsequent stage
- Multi-stage compilation (splice boundaries)

### Capabilities

- **AST manipulation**: Full access to Haskell AST via TH
- **Type introspection**: Can inspect types (reify)
- **Code generation**: Via quotation and splicing
- **Declaration generation**: Generate functions, types, instances
- **Quasi-quotation**: Embed domain-specific languages
- **Compile-time I/O**: runIO for arbitrary IO at compile time

### Sandboxing/Safety

**Limited sandboxing**:
- TH code can execute arbitrary IO (via runIO)
- Can read files, access network
- Runs in GHC process
- Trust-based model

**Safety mechanisms**:
- Staging restrictions prevent some errors
- Type checking after splice expansion
- Can use -ddump-splices to see generated code
- Stage restrictions prevent using undefined values

### User Experience

**Pros**:
- Very powerful
- Type-safe code generation
- Can inspect types at compile time
- Good for boilerplate elimination
- -ddump-splices shows generated code

**Cons**:
- Syntax can be cryptic ($(...) for splices)
- Debugging is challenging
- Error messages can be confusing
- Stage restrictions can be limiting
- Compilation time overhead
- IDE support varies

### Key Trade-offs

**Pros**:
- Extremely powerful metaprogramming
- Zero runtime overhead
- Type-safe generation
- Can eliminate massive boilerplate
- Access to full type information

**Cons**:
- Complex mental model (staging)
- Can execute arbitrary IO (security concern)
- Slow compilation
- Hard to debug
- Learning curve is steep
- Can make code hard to understand

### Notable Examples

- **lens**: Optics library with TH for generating lenses
- **aeson**: JSON library with TH for deriving instances
- **persistent**: Database ORM with TH for schema generation
- **QuickCheck**: Property testing with TH utilities
- **Shakespeare**: HTML/CSS/JS quasi-quoters

---

## Comparative Analysis

### Categorization by Approach

#### 1. **Hygienic Macro Systems**
- **Rust**: Procedural macros with token streams
- **Swift**: Syntax-based macros with SwiftSyntax
- **Scala 3**: Quoted expressions with splices

**Characteristics**: Strong separation between macro code and expanded code, explicit expansion sites, type-safe.

#### 2. **Compile-Time Function Execution**
- **Zig**: comptime keyword forces compile-time evaluation
- **D**: CTFE for any pure function
- **Nim**: static blocks and const evaluation

**Characteristics**: Same language at compile time and runtime, no separate macro language.

#### 3. **Annotation/Attribute Processing**
- **Java**: Annotation processors (JSR 269)
- **C#**: Source generators with Roslyn
- **Kotlin**: KSP (Kotlin Symbol Processing)

**Characteristics**: Read-only AST access, additive only, round-based processing.

#### 4. **Template/String-Based**
- **Go**: go generate with external tools
- **D**: String mixins
- **TypeScript**: Transformer plugins (unofficial)

**Characteristics**: Text-based generation, less type-safe during generation.

#### 5. **AST Manipulation**
- **Haskell**: Template Haskell
- **Nim**: Macro system
- **Scala 2**: Reflection-based macros

**Characteristics**: Direct AST manipulation, very powerful, potentially unsafe.

### Safety Spectrum

**Strongest Sandboxing**:
1. **Zig**: No I/O, deterministic, same language
2. **Swift**: Separate sandbox process, no I/O, syntax-only
3. **Rust**: Separate process, no direct I/O
4. **C#**: Separate AppDomain/process, no I/O

**Moderate Sandboxing**:
5. **Kotlin**: Same process, limited I/O
6. **Java**: Same JVM, read-only AST
7. **Scala 3**: Same process, more restricted than Scala 2

**Limited/No Sandboxing**:
8. **Go**: Full user permissions (explicit)
9. **D**: import() for files, limited execution
10. **Nim**: staticRead, staticExec (arbitrary access)
11. **Haskell**: runIO (arbitrary IO)
12. **TypeScript**: No sandboxing (Node.js process)

### Compilation Speed

**Fastest**:
- **Zig**: Very fast compile-time execution
- **Go**: Simple generation (when cached)
- **D**: Fast templates

**Moderate**:
- **Rust**: Decent with incremental compilation
- **C#**: Good with incremental generators
- **Swift**: Relatively fast
- **Kotlin**: Faster than kapt

**Slower**:
- **Java**: Multiple rounds add overhead
- **Scala**: Both versions are slow
- **Haskell**: Template Haskell is slow
- **Nim**: Can be slow with complex macros

### IDE Support

**Best**:
- **C#**: Visual Studio integration
- **Swift**: Xcode integration
- **Kotlin**: IntelliJ integration
- **Rust**: Improving (rust-analyzer)

**Moderate**:
- **Java**: Decent in IntelliJ/Eclipse
- **Scala**: Metals improving
- **Nim**: Mixed support
- **Zig**: Basic support

**Limited**:
- **Go**: No integration for go generate
- **D**: Limited
- **Haskell**: Basic
- **TypeScript**: Not supported (transformers)

### Learning Curve

**Easier**:
- **Go**: Simple model (just run a program)
- **Zig**: Same language, comptime keyword
- **D**: CTFE is straightforward

**Moderate**:
- **Rust**: Good ecosystem (syn/quote), but separate crate
- **Swift**: New but well-designed
- **C#**: Roslyn is complex but documented
- **Kotlin**: KSP simpler than kapt

**Steeper**:
- **Java**: Annotation processing model
- **Scala**: Quotes/splices (Scala 3) or reflection (Scala 2)
- **Nim**: AST manipulation
- **Haskell**: Staging, splicing, quotation
- **TypeScript**: Unofficial, undocumented

### Power vs Safety Trade-off

```
Power
  ^
  |
  | Haskell TH
  | Nim
  |        Scala 2
  | D
  |          Scala 3
  |     Rust
  | Kotlin
  |   Java    Swift
  | C#
  |         Zig
  | Go
  |
  +---------------------------------> Safety
                                     (Sandboxing)
```

### Key Insights

#### Best for Zero Runtime Overhead
**All approaches** eliminate runtime overhead, but:
- **Zig, D**: Compile-time execution is most seamless
- **Rust, C#**: Best for complex code generation
- **Swift**: Best balance of safety and power

#### Best for Preventing Malicious Code
1. **Zig**: Cannot do I/O, deterministic
2. **Swift**: Sandboxed process, no I/O
3. **Rust**: Separate process, limited capabilities
4. **C#**: Sandboxed, deterministic required

#### Best User Experience
1. **C#**: Visual Studio integration, visible generated code
2. **Swift**: Xcode integration, inline expansion
3. **Kotlin**: IntelliJ integration, incremental
4. **Zig**: Same language, clear errors

#### Most Flexible/Powerful
1. **Haskell**: Template Haskell (arbitrary IO)
2. **Nim**: staticExec, full AST control
3. **D**: String mixins, import()
4. **Scala 2**: Full reflection

#### Best for Correctness
1. **Zig**: Type-safe, deterministic, no I/O
2. **Rust**: Type-safe tokens, separate process
3. **Swift**: Syntax-based, type-safe
4. **C#**: Roslyn typing, deterministic

### Recommendations by Use Case

#### For a New Language (like Wado)

**If prioritizing safety and determinism**:
- **Model after**: Zig's comptime
- **Why**: Same language, no I/O, deterministic, simple mental model
- **Alternative**: Swift's macro system for more structure

**If needing external file access**:
- **Model after**: D's import() (with restrictions)
- **Why**: Can read schema files, config, etc.
- **Caution**: Breaks reproducibility, need clear restrictions

**If prioritizing user experience**:
- **Model after**: C# source generators
- **Why**: Incremental, IDE-visible, type-safe
- **Alternative**: Swift macros for simpler model

**If allowing maximum flexibility**:
- **Model after**: Nim or Haskell
- **Why**: Most powerful, arbitrary code execution
- **Caution**: Security and reproducibility concerns

#### Hybrid Approach

Consider **multi-tier approach**:

1. **Tier 1 (Safe)**: Zig-like comptime (no I/O, deterministic)
   - Type introspection
   - Code generation
   - Generic programming

2. **Tier 2 (Controlled I/O)**: D-like import (with restrictions)
   - Read specific file types (schemas, config)
   - Whitelist of allowed paths
   - Deterministic (files hashed/tracked)

3. **Tier 3 (Explicit)**: Go-like external generation
   - Arbitrary code execution
   - Generated code committed to repo
   - Explicit and visible

### Lessons for Wado

Based on Wado's context (WebAssembly, WASI, systems programming):

1. **Prefer Zig's model**: Same language, no I/O, deterministic
2. **Add D-style import()**: For reading WIT files, schemas (with restrictions)
3. **Keep it simple**: Avoid complex staging/macro languages
4. **Make it visible**: Clear what code is generated
5. **Strong sandboxing**: Wasm already sandboxed, keep compile-time same
6. **Type-safe**: Leverage Wado's type system for generated code
7. **Incremental**: Cache results to keep compilation fast
8. **No arbitrary I/O**: Fits Wasm philosophy, ensures reproducibility

### Summary Table

| Language   | Mechanism          | Sandboxing | Speed    | IDE Support | Power  | Safety |
|------------|-------------------|------------|----------|-------------|--------|--------|
| Rust       | Proc Macros       | Strong     | Moderate | Good        | High   | High   |
| Java       | Annotation Proc   | Moderate   | Slow     | Moderate    | Medium | High   |
| Go         | go generate       | None       | Fast*    | None        | High   | Low    |
| Zig        | comptime          | Strong     | Fast     | Basic       | High   | High   |
| C#         | Source Gen        | Strong     | Good     | Excellent   | Medium | High   |
| Kotlin     | KSP               | Moderate   | Good     | Good        | Medium | High   |
| Swift      | Macros            | Strong     | Good     | Excellent   | Medium | High   |
| Scala 3    | Quotes/Splices    | Moderate   | Slow     | Moderate    | High   | Medium |
| D          | CTFE/Mixins       | Limited    | Fast     | Limited     | Very High | Medium |
| Nim        | Macros            | Limited    | Moderate | Mixed       | Very High | Low |
| TypeScript | Transformers      | None       | N/A      | None        | High   | Low    |
| Haskell    | Template Haskell  | Limited    | Slow     | Basic       | Very High | Low |

*Fast when cached, but requires manual execution

---

## Conclusion

The landscape of compile-time code generation shows clear trends:

1. **Movement toward safety**: Newer systems (Swift, Zig, C#) prioritize sandboxing
2. **Same language preferred**: Avoiding separate macro languages (Zig, D, Nim)
3. **IDE integration critical**: Modern systems integrate with tooling (C#, Swift)
4. **Determinism valued**: Incremental compilation requires deterministic generation
5. **Type safety paramount**: Using compiler's type system to validate generated code

For Wado, **Zig's comptime model appears ideal**: same language, no I/O, deterministic, type-safe, and fits WebAssembly's sandboxed philosophy. Consider adding D-style import() with restrictions for reading external schemas/configs, but default to pure compile-time execution.

The key is keeping "magic" controllable and visible while providing enough power to eliminate boilerplate and enable abstractions that would otherwise require runtime reflection.
