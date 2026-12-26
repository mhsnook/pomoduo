/// The named tests of the call, in one place so that Quint starts once for them. The
/// ones in `intentionTest.qnt` are about the whole product, and run beside these.
module checkTest {
  import oneCallTest.* from "./oneCallTest"
  import oneCallMistakesTest.* from "./oneCallTest"
  import flagsTest.* from "./flagsTest"
  import mutedTest.* from "./flagsTest"
}
