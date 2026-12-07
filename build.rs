fn main() {
    println!("cargo:rerun-if-changed=logo.ico");
    println!("cargo:rerun-if-changed=resource.rc");
    let _ = embed_resource::compile("resource.rc", embed_resource::NONE);
}
