defmodule Ethers.TypedData.Encoder do
  @moduledoc false

  # The pure EIP-712 (https://eips.ethereum.org/EIPS/eip-712) encoding / hashing engine.
  #
  # This is the internal implementation of the EIP-712 algorithm (encodeType, typeHash,
  # encodeData, hashStruct, the domain separator and the final signing digest). The public
  # documented surface lives on `Ethers.TypedData`; this module holds the logic so it can be unit
  # tested in isolation.
  #
  # All hashing uses keccak-256 (`Ethers.keccak_module/0`) and all atomic member words are produced
  # with the same ABI.TypeEncoder machinery used elsewhere in the library, so encoding is
  # byte-for-byte consistent with the ABI layer.

  alias Ethers.TypedData
  alias Ethers.TypedData.Domain
  alias Ethers.TypedData.Field
  alias Ethers.Utils

  @typedoc "A 32-byte keccak-256 hash (binary)."
  @type hash :: binary()

  @doc """
  Returns the EIP-712 `encodeType` string for `type_name`.

  The primary type is rendered first, followed by every transitively referenced struct type
  sorted alphabetically by name. Each type renders as `Name(type1 field1,type2 field2,...)`.

  ## Example

      iex> td = Ethers.TypedData.new!(
      ...>   types: %{
      ...>     "Person" => [%{name: "name", type: "string"}, %{name: "wallet", type: "address"}],
      ...>     "Mail" => [
      ...>       %{name: "from", type: "Person"},
      ...>       %{name: "to", type: "Person"},
      ...>       %{name: "contents", type: "string"}
      ...>     ]
      ...>   },
      ...>   primary_type: "Mail",
      ...>   domain: [name: "Ether Mail"],
      ...>   message: %{}
      ...> )
      iex> Ethers.TypedData.Encoder.encode_type(td, "Mail")
      "Mail(Person from,Person to,string contents)Person(string name,address wallet)"
  """
  @spec encode_type(TypedData.t(), String.t()) :: String.t()
  def encode_type(%TypedData{types: types}, type_name) do
    deps = collect_dependencies(types, type_name, MapSet.new())

    sorted_deps =
      deps
      |> MapSet.delete(type_name)
      |> MapSet.to_list()
      |> Enum.sort()

    Enum.map_join([type_name | sorted_deps], &render_type(types, &1))
  end

  @doc """
  Returns `keccak256(encode_type(typed_data, type_name))` as a 32-byte binary.
  """
  @spec type_hash(TypedData.t(), String.t()) :: hash()
  def type_hash(%TypedData{} = typed_data, type_name) do
    typed_data
    |> encode_type(type_name)
    |> keccak()
  end

  @doc """
  Returns `typeHash ‖ word₁ ‖ word₂ ‖ …`, one 32-byte word per member of `type_name`.

  `value` must be a string-keyed map holding a value for each member of `type_name`.
  """
  @spec encode_data(TypedData.t(), String.t(), map()) :: binary()
  def encode_data(%TypedData{types: types} = typed_data, type_name, value) do
    fields = Map.fetch!(types, type_name)

    words =
      Enum.map_join(fields, fn %Field{name: name, type: type} ->
        encode_field(type, Map.fetch!(value, name), typed_data)
      end)

    type_hash(typed_data, type_name) <> words
  end

  @doc """
  Returns `keccak256(encode_data(typed_data, type_name, value))` as a 32-byte binary.
  """
  @spec hash_struct(TypedData.t(), String.t(), map()) :: hash()
  def hash_struct(%TypedData{} = typed_data, type_name, value) do
    typed_data
    |> encode_data(type_name, value)
    |> keccak()
  end

  @doc """
  Returns the EIP-712 domain separator (`hashStruct("EIP712Domain", domain)`) as a 32-byte binary.

  Only the present (non-nil) domain fields participate, in canonical EIP-712 order.
  """
  @spec domain_separator(TypedData.t()) :: hash()
  def domain_separator(%TypedData{domain: %Domain{} = domain}) do
    fields = Domain.present_fields(domain)

    value =
      Map.new(fields, fn %Field{name: name} -> {name, domain_field_value(domain, name)} end)

    domain_typed_data = %TypedData{
      domain: domain,
      types: %{"EIP712Domain" => fields},
      primary_type: "EIP712Domain",
      message: value
    }

    hash_struct(domain_typed_data, "EIP712Domain", value)
  end

  @doc """
  Returns the EIP-712 signing digest of `typed_data`.

  This is `keccak256(0x19 ‖ 0x01 ‖ domainSeparator ‖ hashStruct(primaryType, message))`.

  ## Parameters

  - `typed_data` - the `Ethers.TypedData` to hash.
  - `format` - either `:bin` (default, returns the raw 32-byte binary) or `:hex` (returns a
    `0x`-prefixed hex string).
  """
  @spec hash(TypedData.t()) :: hash()
  @spec hash(TypedData.t(), :bin | :hex) :: binary() | String.t()
  def hash(typed_data, format \\ :bin)

  def hash(%TypedData{} = typed_data, :bin) do
    domain_separator = domain_separator(typed_data)
    struct_hash = hash_struct(typed_data, typed_data.primary_type, typed_data.message)

    keccak(<<0x19, 0x01>> <> domain_separator <> struct_hash)
  end

  def hash(%TypedData{} = typed_data, :hex) do
    typed_data
    |> hash(:bin)
    |> Utils.hex_encode()
  end

  # --- internal helpers -----------------------------------------------------

  # Transitively collects the set of struct type names referenced from `type_name` (inclusive).
  @spec collect_dependencies(map(), String.t(), MapSet.t()) :: MapSet.t()
  defp collect_dependencies(types, type_name, acc) do
    if MapSet.member?(acc, type_name) do
      acc
    else
      acc = MapSet.put(acc, type_name)

      types
      |> Map.fetch!(type_name)
      |> Enum.reduce(acc, &collect_field_dependencies(types, &1, &2))
    end
  end

  @spec collect_field_dependencies(map(), Field.t(), MapSet.t()) :: MapSet.t()
  defp collect_field_dependencies(types, %Field{type: type}, acc) do
    base = base_type(type)

    if Map.has_key?(types, base) do
      collect_dependencies(types, base, acc)
    else
      acc
    end
  end

  @spec render_type(map(), String.t()) :: String.t()
  defp render_type(types, type_name) do
    members =
      types
      |> Map.fetch!(type_name)
      |> Enum.map_join(",", fn %Field{name: name, type: type} -> "#{type} #{name}" end)

    "#{type_name}(#{members})"
  end

  # Encodes a single member to its 32-byte word (or the intermediate hash for arrays/references).
  @spec encode_field(String.t(), term(), TypedData.t()) :: binary()
  defp encode_field(type, value, %TypedData{types: types} = typed_data) do
    cond do
      array_type?(type) ->
        element_type = element_type(type)

        value
        |> Enum.map_join(fn element -> encode_field(element_type, element, typed_data) end)
        |> keccak()

      Map.has_key?(types, base_type(type)) ->
        hash_struct(typed_data, base_type(type), value)

      true ->
        encode_atomic(type, value)
    end
  end

  @spec encode_atomic(String.t(), term()) :: binary()
  defp encode_atomic(type, value) do
    case ABI.FunctionSelector.decode_type(type) do
      :string ->
        keccak(value)

      :bytes ->
        keccak(bytes_value!(type, value))

      {:bytes, _size} = type_tuple ->
        encode_word(bytes_value!(type, value), type_tuple)

      {kind, _bits} when kind in [:uint, :int] ->
        # 256-bit two's complement. integer_value!/2 has checked the range, and ex_abi is not
        # used here because it rejects the minimum of every intN.
        <<integer_value!(type, value)::size(256)>>

      :address ->
        <<0::96>> <> address_value!(value)

      :bool ->
        encode_word(value, :bool)

      _other ->
        raise ArgumentError, "unsupported EIP-712 type: #{inspect(type)}"
    end
  end

  @doc false
  # An `address` value: a `0x` hex string of 40 hex characters, returned as its 20 bytes. Raw
  # binaries and anything else are rejected rather than padded into a word.
  @spec address_value(term()) ::
          {:ok, <<_::160>>} | {:error, {:invalid_address, String.t(), term()}}
  def address_value(value) do
    # Base.decode16/2, not Utils.hex_decode/1, which would strip a second "0x" and return fewer
    # than 20 bytes for "0x0x...".
    with <<"0x", hex::binary-size(40)>> <- value,
         {:ok, <<_::160>> = address} <- Base.decode16(hex, case: :mixed) do
      {:ok, address}
    else
      _invalid -> {:error, {:invalid_address, "address", value}}
    end
  end

  @doc false
  @spec address_value!(term()) :: <<_::160>>
  def address_value!(value) do
    case address_value(value) do
      {:ok, address} -> address
      {:error, _reason} -> raise ArgumentError, "invalid address value: #{inspect(value)}"
    end
  end

  @doc false
  # A `bytes`/`bytesN` value as raw bytes: any binary for `bytes`, exactly N bytes for `bytesN`.
  # Values are never hex-decoded, whatever they start with.
  @spec bytes_value(String.t(), term()) ::
          {:ok, binary()} | {:error, {:invalid_bytes, String.t(), term()}}
  def bytes_value(type, value) do
    valid? =
      case ABI.FunctionSelector.decode_type(type) do
        :bytes -> is_binary(value)
        {:bytes, size} -> is_binary(value) and byte_size(value) == size
      end

    if valid?, do: {:ok, value}, else: {:error, {:invalid_bytes, type, value}}
  end

  @doc false
  @spec bytes_value!(String.t(), term()) :: binary()
  def bytes_value!(type, value) do
    case bytes_value(type, value) do
      {:ok, bytes} -> bytes
      {:error, _reason} -> raise ArgumentError, "invalid #{type} value: #{inspect(value)}"
    end
  end

  @doc false
  # The integer a `uintN`/`intN` value denotes: an integer or a decimal string, within the type's
  # range. Hashing and `TypedData.to_eip712_json/1` both go through here, so they always agree on
  # a value, and a string is never hashed as raw bytes. Hex strings are rejected rather than
  # detected by their `0x` prefix.
  @spec integer_value(String.t(), term()) ::
          {:ok, integer()} | {:error, {:invalid_integer, String.t(), term()}}
  def integer_value(type, value) do
    with {:ok, integer} <- parse_integer(value),
         true <- in_range?(ABI.FunctionSelector.decode_type(type), integer) do
      {:ok, integer}
    else
      _invalid -> {:error, {:invalid_integer, type, value}}
    end
  end

  @doc false
  @spec integer_value!(String.t(), term()) :: integer()
  def integer_value!(type, value) do
    case integer_value(type, value) do
      {:ok, integer} -> integer
      {:error, _reason} -> raise ArgumentError, "invalid #{type} value: #{inspect(value)}"
    end
  end

  @spec parse_integer(term()) :: {:ok, integer()} | :error
  defp parse_integer(value) when is_integer(value), do: {:ok, value}

  # 78 digits fit any 256-bit value; the cap keeps huge strings from being parsed at all.
  defp parse_integer(value) when is_binary(value) do
    if Regex.match?(~r/\A-?[0-9]{1,78}\z/, value),
      do: {:ok, String.to_integer(value)},
      else: :error
  end

  defp parse_integer(_value), do: :error

  @spec in_range?({:uint | :int, pos_integer()}, integer()) :: boolean()
  defp in_range?({:uint, bits}, integer), do: integer >= 0 and integer < 2 ** bits

  defp in_range?({:int, bits}, integer),
    do: integer >= -(2 ** (bits - 1)) and integer < 2 ** (bits - 1)

  @spec encode_word(term(), ABI.FunctionSelector.type()) :: binary()
  defp encode_word(prepared, type_tuple) do
    ABI.TypeEncoder.encode([prepared], [type_tuple])
  end

  @spec domain_field_value(Domain.t(), String.t()) :: binary() | non_neg_integer() | nil
  defp domain_field_value(%Domain{} = domain, "name"), do: domain.name
  defp domain_field_value(%Domain{} = domain, "version"), do: domain.version
  defp domain_field_value(%Domain{} = domain, "chainId"), do: domain.chain_id
  defp domain_field_value(%Domain{} = domain, "verifyingContract"), do: domain.verifying_contract
  defp domain_field_value(%Domain{} = domain, "salt"), do: domain.salt

  # True when `type` has an array suffix (`T[]` or `T[n]`).
  @spec array_type?(String.t()) :: boolean()
  defp array_type?(type), do: Regex.match?(~r/\[\d*\]$/, type)

  # Removes ONE array-suffix level (`T[][]` -> `T[]`, `T[n]` -> `T`).
  @spec element_type(String.t()) :: String.t()
  defp element_type(type), do: Regex.replace(~r/\[\d*\]$/, type, "")

  # Strips ALL array suffixes returning the base struct/atomic name.
  @spec base_type(String.t()) :: String.t()
  defp base_type(type), do: type |> String.split("[", parts: 2) |> hd()

  @spec keccak(binary()) :: hash()
  defp keccak(binary), do: Ethers.keccak_module().hash_256(binary)
end
