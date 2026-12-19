defmodule Ethers.TypedDataTest do
  use ExUnit.Case

  doctest Ethers.TypedData
  doctest Ethers.TypedData.Domain
  doctest Ethers.TypedData.Field

  alias Ethers.TypedData
  alias Ethers.TypedData.Domain
  alias Ethers.TypedData.Field

  @mail_types %{
    "Person" => [
      %{name: "name", type: "string"},
      %{name: "wallet", type: "address"}
    ],
    "Mail" => [
      %{name: "from", type: "Person"},
      %{name: "to", type: "Person"},
      %{name: "contents", type: "string"}
    ]
  }

  @domain [
    name: "Ether Mail",
    version: "1",
    chain_id: 1,
    verifying_contract: "0xCcCCccccCCCCcCCCCCCcCcCccCcCCCcCcccccccC"
  ]

  @message %{
    "from" => %{"name" => "Cow", "wallet" => "0xCD2a3d9F938E13CD947Ec05AbC7FE734Df8DD826"},
    "to" => %{"name" => "Bob", "wallet" => "0xbBbBBBBbbBBBbbbBbbBbbbbBBbBbbbbBbBbbBBbB"},
    "contents" => "Hello, Bob!"
  }

  describe "new/1" do
    test "builds the Mail/Person example and normalizes types to Field structs" do
      assert {:ok, typed_data} =
               TypedData.new(
                 types: @mail_types,
                 primary_type: "Mail",
                 domain: @domain,
                 message: @message
               )

      assert %TypedData{primary_type: "Mail"} = typed_data
      assert %Domain{name: "Ether Mail", chain_id: 1} = typed_data.domain

      assert typed_data.types["Person"] == [
               %Field{name: "name", type: "string"},
               %Field{name: "wallet", type: "address"}
             ]

      assert typed_data.types["Mail"] == [
               %Field{name: "from", type: "Person"},
               %Field{name: "to", type: "Person"},
               %Field{name: "contents", type: "string"}
             ]
    end

    test "accepts fields as maps with string keys and as Field structs" do
      types = %{
        "Person" => [
          %{"name" => "name", "type" => "string"},
          %Field{name: "wallet", type: "address"}
        ]
      }

      assert {:ok, typed_data} =
               TypedData.new(
                 types: types,
                 primary_type: "Person",
                 domain: %{},
                 message: %{"name" => "Cow"}
               )

      assert typed_data.types["Person"] == [
               %Field{name: "name", type: "string"},
               %Field{name: "wallet", type: "address"}
             ]
    end

    test "normalizes message atom keys to string keys" do
      assert {:ok, typed_data} =
               TypedData.new(
                 types: @mail_types,
                 primary_type: "Mail",
                 domain: @domain,
                 message: %{
                   from: %{name: "Cow", wallet: "0xCD2a3d9F938E13CD947Ec05AbC7FE734Df8DD826"},
                   contents: "Hello, Bob!"
                 }
               )

      assert typed_data.message == %{
               "from" => %{
                 "name" => "Cow",
                 "wallet" => "0xCD2a3d9F938E13CD947Ec05AbC7FE734Df8DD826"
               },
               "contents" => "Hello, Bob!"
             }
    end

    test "string message keys are preserved" do
      assert {:ok, typed_data} =
               TypedData.new(
                 types: @mail_types,
                 primary_type: "Mail",
                 domain: @domain,
                 message: @message
               )

      assert typed_data.message == @message
    end

    test "accepts a Domain struct for :domain" do
      domain = Domain.new(@domain)

      assert {:ok, typed_data} =
               TypedData.new(
                 types: @mail_types,
                 primary_type: "Mail",
                 domain: domain,
                 message: @message
               )

      assert typed_data.domain == domain
    end

    test "returns error when primary_type is not defined in types" do
      assert {:error, {:unknown_primary_type, "Ghost"}} =
               TypedData.new(
                 types: @mail_types,
                 primary_type: "Ghost",
                 domain: @domain,
                 message: @message
               )
    end

    test "returns error when a member references an undefined struct type" do
      types = %{
        "Mail" => [
          %{name: "from", type: "Person"},
          %{name: "contents", type: "string"}
        ]
      }

      assert {:error, {:undefined_type, "Person"}} =
               TypedData.new(
                 types: types,
                 primary_type: "Mail",
                 domain: @domain,
                 message: @message
               )
    end

    test "allows array member types referencing defined structs" do
      types = %{
        "Person" => [%{name: "name", type: "string"}],
        "Group" => [%{name: "members", type: "Person[]"}]
      }

      assert {:ok, _typed_data} =
               TypedData.new(
                 types: types,
                 primary_type: "Group",
                 domain: %{},
                 message: %{"members" => []}
               )
    end

    test "accepts integers and decimal strings within range" do
      for {type, value} <- [
            {"uint256", 0},
            {"uint256", "1000000"},
            {"uint256", 2 ** 256 - 1},
            {"uint256", Integer.to_string(2 ** 256 - 1)},
            {"uint256", nil},
            {"uint8", 255},
            {"int8", -128},
            {"int8", "-128"},
            {"int8", 127},
            {"int", "-5"}
          ] do
        assert {:ok, _typed_data} = new_with_value(type, value), "#{type} #{inspect(value)}"
      end
    end

    test "returns error for invalid or out-of-range integer values" do
      for {type, value} <- [
            {"uint256", "abc"},
            {"uint256", ""},
            {"uint256", " 1"},
            {"uint256", "1.5"},
            {"uint256", "+1"},
            {"uint256", "1_000"},
            {"uint256", "0x1"},
            {"uint256", "0xf4240"},
            {"uint256", "0x"},
            {"uint256", "-1"},
            {"uint256", -1},
            {"uint256", 2 ** 256},
            {"uint256", String.duplicate("1", 79)},
            {"uint256", <<1, 2, 3>>},
            {"uint256", true},
            {"uint8", 256},
            {"int8", -129},
            {"int8", 128}
          ] do
        assert {:error, {:invalid_integer, ^type, ^value}} = new_with_value(type, value),
               "#{type} #{inspect(value)}"
      end
    end

    test "returns error for invalid integers in nested structs and arrays" do
      types = %{
        "Item" => [%{name: "amount", type: "uint256"}],
        "Order" => [%{name: "items", type: "Item[]"}, %{name: "ids", type: "uint8[2][]"}]
      }

      new_order = fn message ->
        TypedData.new(types: types, primary_type: "Order", domain: %{}, message: message)
      end

      assert {:ok, _typed_data} =
               new_order.(%{"items" => [%{"amount" => "7"}], "ids" => [[1, "2"]]})

      assert {:error, {:invalid_integer, "uint256", "x"}} =
               new_order.(%{"items" => [%{"amount" => "7"}, %{"amount" => "x"}], "ids" => []})

      assert {:error, {:invalid_integer, "uint8", 300}} =
               new_order.(%{"items" => [], "ids" => [[1, 2], [3, 300]]})
    end

    test "returns error for an invalid domain chain_id or salt" do
      new_with_domain = fn domain ->
        TypedData.new(types: @mail_types, primary_type: "Mail", domain: domain, message: @message)
      end

      assert {:error, {:invalid_integer, "uint256", "mainnet"}} =
               new_with_domain.(name: "Ether Mail", chain_id: "mainnet")

      assert {:error, {:invalid_integer, "uint256", "0x1"}} =
               new_with_domain.(name: "Ether Mail", chain_id: "0x1")

      hex_salt = "0x" <> String.duplicate("ab", 32)

      assert {:error, {:invalid_bytes, "bytes32", ^hex_salt}} =
               new_with_domain.(name: "Ether Mail", salt: hex_salt)

      assert {:ok, _typed_data} = new_with_domain.(name: "Ether Mail", salt: <<0xAB::256>>)
    end

    test "accepts raw binaries of the right size for bytes values" do
      for {type, value} <- [
            {"bytes4", <<1, 2, 3, 4>>},
            {"bytes32", <<0::256>>},
            {"bytes", <<>>},
            {"bytes", "0xdeadbeef"}
          ] do
        assert {:ok, _typed_data} = new_with_value(type, value), "#{type} #{inspect(value)}"
      end
    end

    test "returns error for bytes values that are not raw binaries of the right size" do
      for {type, value} <- [
            {"bytes32", :binary.copy(<<1>>, 31)},
            {"bytes32", :binary.copy(<<1>>, 33)},
            {"bytes32", "0x" <> String.duplicate("ab", 32)},
            {"bytes4", "0x01020304"},
            {"bytes32", 123},
            {"bytes", 123}
          ] do
        assert {:error, {:invalid_bytes, ^type, ^value}} = new_with_value(type, value),
               "#{type} #{inspect(value)}"
      end
    end

    test "returns error for address values that are not 0x hex strings" do
      raw = :binary.copy(<<0xB0>>, 20)

      for value <- [
            raw,
            "abc",
            5,
            <<1>>,
            "0x" <> String.duplicate("a", 39),
            "0x" <> String.duplicate("a", 41),
            "0x" <> String.duplicate("z", 40),
            "0x0x" <> String.duplicate("ab", 19),
            "0x0x0x" <> String.duplicate("ab", 18),
            String.duplicate("a", 40)
          ] do
        assert {:error, {:invalid_address, "address", ^value}} = new_with_value("address", value),
               inspect(value)
      end

      assert {:error, {:invalid_address, "address", ^raw}} =
               TypedData.new(
                 types: @mail_types,
                 primary_type: "Mail",
                 domain: [name: "Ether Mail", verifying_contract: raw],
                 message: @message
               )
    end

    test "returns error for malformed type strings" do
      for type <- ["uint256[ ]", "uint256[2 ]", "uint256[] ", " uint256", "uint256[x]"] do
        assert {:error, {:invalid_type, ^type}} = new_with_value(type, []), inspect(type)
      end
    end

    test "does not raise for a struct type named like an unsupported atomic type" do
      types = %{"uint7" => [%{name: "a", type: "uint8"}], "T" => [%{name: "v", type: "uint7"}]}

      assert {:ok, _typed_data} =
               TypedData.new(
                 types: types,
                 primary_type: "T",
                 domain: %{},
                 message: %{"v" => "ab"}
               )
    end

    test "returns error for integer widths Solidity does not have" do
      for type <- ["uint7", "uint300", "uint0", "int0", "int264"] do
        assert {:error, {:undefined_type, ^type}} = new_with_value(type, 1), type
      end
    end

    defp new_with_value(type, value) do
      TypedData.new(
        types: %{"Thing" => [%{name: "value", type: type}]},
        primary_type: "Thing",
        domain: %{},
        message: %{"value" => value}
      )
    end
  end

  describe "new!/1" do
    test "returns the struct on success" do
      assert %TypedData{primary_type: "Mail"} =
               TypedData.new!(
                 types: @mail_types,
                 primary_type: "Mail",
                 domain: @domain,
                 message: @message
               )
    end

    test "raises on unknown primary type" do
      assert_raise ArgumentError, ~r/unknown_primary_type/, fn ->
        TypedData.new!(
          types: @mail_types,
          primary_type: "Ghost",
          domain: @domain,
          message: @message
        )
      end
    end

    test "raises on undefined referenced type" do
      types = %{"Mail" => [%{name: "from", type: "Person"}]}

      assert_raise ArgumentError, ~r/undefined_type/, fn ->
        TypedData.new!(
          types: types,
          primary_type: "Mail",
          domain: @domain,
          message: %{}
        )
      end
    end
  end

  describe "Domain.new/1" do
    test "builds from a keyword list" do
      assert %Domain{
               name: "Ether Mail",
               version: "1",
               chain_id: 1,
               verifying_contract: "0xCcCCccccCCCCcCCCCCCcCcCccCcCCCcCcccccccC",
               salt: nil
             } = Domain.new(@domain)
    end

    test "builds from a map with atom and string keys" do
      assert %Domain{name: "A", chain_id: 5} = Domain.new(%{name: "A", chain_id: 5})
      assert %Domain{name: "A", chain_id: 5} = Domain.new(%{"name" => "A", "chain_id" => 5})
    end

    test "returns an existing Domain struct unchanged" do
      domain = Domain.new(@domain)
      assert Domain.new(domain) == domain
    end
  end

  describe "Domain.present_fields/1" do
    test "returns only non-nil fields in canonical order with solidity types" do
      domain =
        Domain.new(
          name: "Ether Mail",
          version: "1",
          chain_id: 1,
          verifying_contract: "0xCcCCccccCCCCcCCCCCCcCcCccCcCCCcCcccccccC"
        )

      assert Domain.present_fields(domain) == [
               %Field{name: "name", type: "string"},
               %Field{name: "version", type: "string"},
               %Field{name: "chainId", type: "uint256"},
               %Field{name: "verifyingContract", type: "address"}
             ]
    end

    test "includes salt as bytes32 and preserves canonical ordering" do
      domain = Domain.new(chain_id: 1, salt: <<0::256>>, name: "A")

      assert Domain.present_fields(domain) == [
               %Field{name: "name", type: "string"},
               %Field{name: "chainId", type: "uint256"},
               %Field{name: "salt", type: "bytes32"}
             ]
    end

    test "returns an empty list for an empty domain" do
      assert Domain.present_fields(Domain.new(%{})) == []
    end
  end
end
