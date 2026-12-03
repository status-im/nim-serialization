import
  unittest2,
  ../serialization,
  ./otherencode

{.used.}

type
  TestObj = object
    number: int

  XyzReader = object

  Distinct = distinct TestObj

  # Larger than two registers, so it is returned through memory.
  PartialObj = object
    count: int
    values: seq[int]

  PartialReader = object

proc readValue(r: XyzReader, value: var TestObj) =
  value.number = 13

proc init(T: type XyzReader, stream: InputStream): T =
  XyzReader()

serializationFormat Xyz
Xyz.setReader XyzReader

# Fills heap-owning fields, then fails, like a decoder hitting truncated input.
proc readValue(
    r: PartialReader, value: var PartialObj
) {.raises: [SerializationError].} =
  value.count = 1
  value.values.add 1
  raise newException(SerializationError, "truncated")

proc init(T: type PartialReader, stream: InputStream): T =
  PartialReader()

serializationFormat Partial
Partial.setReader PartialReader

serializationFormat Abc
serializationFormat Def

Distinct.serializesAsBase(Xyz, Abc, Def)

template someType: type =
  typedesc[TestObj]

suite "object serialization":
  test "readValue":
    let z = Xyz.decode("", TestObj)
    check z.number == 13

    var r: XyzReader
    let x = r.readValue(TestObj)
    check x.number == 13

  test "decode should expand input once":
    var i = 0
    proc myInput(): string =
      i += 1
    discard Xyz.decode(myInput().toOpenArrayByte(0, -1), someType())
    check i == 1

  test "failed decode leaves no partially filled result behind":
    # https://github.com/nim-lang/Nim/issues/26864: on Nim 2.4 `cpp --mm:orc`,
    # a raise after `result` owns heap data freed it twice.
    for _ in 0 ..< 3:
      expect SerializationError:
        discard Partial.decode("", PartialObj)
      var r: PartialReader
      expect SerializationError:
        discard r.readValue(PartialObj)

  test "serializesAsBase picks up base serializer":
    let z = Xyz.decode("", Distinct)
    check TestObj(z).number == 13


# Make sure we don't encroach on other uses of "encode"
discard Base64Pad.encode(@[byte 1, 2 ,3])
