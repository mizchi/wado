///|
fn main {
  @sync_io.Writer::write_sync(@stdio.stdout, "Hello, World!\n") catch {
    _ => ()
  }
}
