defmodule TUIFeatures.Input.ImageInput do
  @moduledoc """
  ImageInput module for handling image input in the TUI.

  Supports image pasting, file attachment, base64 encoding,
  format validation, and metadata display.
  """

  defstruct [
    :images,
    :current_image,
    :preview_mode,
    :metadata
  ]

  @supported_formats ["png", "jpg", "jpeg", "gif", "bmp", "webp"]
  @max_file_size 10 * 1024 * 1024  # 10MB

  @doc """
  Creates a new ImageInput instance.
  """
  def new do
    %__MODULE__{
      images: [],
      current_image: nil,
      preview_mode: false,
      metadata: %{}
    }
  end

  @doc """
  Handles image paste from clipboard (simulated via file path).
  """
  def paste_from_clipboard(state, clipboard_path) do
    case validate_and_load_image(clipboard_path) do
      {:ok, image_data} ->
        new_image = %{
          path: clipboard_path,
          data: image_data,
          base64: encode_base64(image_data),
          metadata: extract_metadata(image_data)
        }

        new_images = [new_image | state.images]
        %__MODULE__{state |
          images: new_images,
          current_image: new_image,
          metadata: new_image.metadata
        }
      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Attaches an image file from the file system.
  """
  def attach_file(state, file_path) do
    paste_from_clipboard(state, file_path)
  end

  @doc """
  Processes CLI arguments for image files.
  """
  def process_cli_args(state, args) do
    image_args = Enum.filter(args, &image_file?/1)

    Enum.reduce(image_args, state, fn path, acc ->
      case attach_file(acc, path) do
        %__MODULE__{} = new_state -> new_state
        {:error, _reason} -> acc  # Skip invalid files
      end
    end)
  end

  @doc """
  Gets the current image's base64 data for transmission.
  """
  def get_base64_data(state) do
    case state.current_image do
      nil -> nil
      image -> image.base64
    end
  end

  @doc """
  Gets all images' base64 data.
  """
  def get_all_base64_data(state) do
    Enum.map(state.images, & &1.base64)
  end

  @doc """
  Toggles preview mode.
  """
  def toggle_preview(state) do
    %__MODULE__{state | preview_mode: !state.preview_mode}
  end

  @doc """
  Gets formatted metadata for display.
  """
  def get_display_metadata(state) do
    case state.metadata do
      %{} = meta ->
        """
        Image Metadata:
        - Format: #{Map.get(meta, :format, "Unknown")}
        - Size: #{Map.get(meta, :size, "Unknown")} bytes
        - Dimensions: #{Map.get(meta, :width, "?")}x#{Map.get(meta, :height, "?")}
        - Base64 Length: #{String.length(get_base64_data(state) || "")}
        """
      _ ->
        "No image metadata available"
    end
  end

  @doc """
  Clears all images.
  """
  def clear_images(state) do
    %__MODULE__{state |
      images: [],
      current_image: nil,
      metadata: %{},
      preview_mode: false
    }
  end

  @doc """
  Selects an image by index.
  """
  def select_image(state, index) do
    case Enum.at(state.images, index) do
      nil ->
        {:error, :invalid_index}
      image ->
        %__MODULE__{state |
          current_image: image,
          metadata: image.metadata
        }
    end
  end

  # Private functions

  @doc """
  Validates and loads an image file.
  """
  defp validate_and_load_image(path) do
    cond do
      not File.exists?(path) ->
        {:error, :file_not_found}
      not image_file?(path) ->
        {:error, :invalid_format}
      file_too_large?(path) ->
        {:error, :file_too_large}
      true ->
        case File.read(path) do
          {:ok, data} -> {:ok, data}
          {:error, reason} -> {:error, reason}
        end
    end
  end

  @doc """
  Checks if a file is an image based on extension.
  """
  defp image_file?(path) do
    ext = path
          |> Path.extname()
          |> String.downcase()
          |> String.trim_leading(".")

    ext in @supported_formats
  end

  @doc """
  Checks if file size exceeds the limit.
  """
  defp file_too_large?(path) do
    case File.stat(path) do
      {:ok, stat} -> stat.size > @max_file_size
      {:error, _} -> true
    end
  end

  @doc """
  Encodes binary data to base64.
  """
  defp encode_base64(data) do
    Base.encode64(data)
  end

  @doc """
  Extracts metadata from image data.
  """
  defp extract_metadata(data) do
    size = byte_size(data)
    format = detect_format(data)

    # Basic metadata extraction
    %{
      format: format,
      size: size,
      width: detect_width(data, format),
      height: detect_height(data, format)
    }
  end

  @doc """
  Detects image format from binary data.
  """
  defp detect_format(<<0x89, 0x50, 0x4E, 0x47, _::binary>>), do: "PNG"
  defp detect_format(<<0xFF, 0xD8, _::binary>>), do: "JPEG"
  defp detect_format(<<0x47, 0x49, 0x46, _::binary>>), do: "GIF"
  defp detect_format(<<0x42, 0x4D, _::binary>>), do: "BMP"
  defp detect_format(<<0x52, 0x49, 0x46, 0x46, _::binary>>), do: "WEBP"
  defp detect_format(_), do: "Unknown"

  @doc """
  Detects image width (simplified implementation).
  """
  defp detect_width(_data, "PNG"), do: 0  # Would need proper PNG parsing
  defp detect_width(_data, "JPEG"), do: 0  # Would need proper JPEG parsing
  defp detect_width(_data, _), do: 0

  @doc """
  Detects image height (simplified implementation).
  """
  defp detect_height(_data, "PNG"), do: 0
  defp detect_height(_data, "JPEG"), do: 0
  defp detect_height(_data, _), do: 0
end
