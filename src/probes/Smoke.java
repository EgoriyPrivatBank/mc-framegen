public class Smoke {
    public static void main(String[] args) throws Exception {
        String dll = args.length > 0 ? args[0] : "dxgi.dll";
        System.out.println("loading " + dll);
        System.load(dll);
        System.out.println("loaded");
        Thread.sleep(6000);
        System.out.println("done");
    }
}
