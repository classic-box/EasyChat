local color_white = color_white
local AVERAGE_AMOUNT_OF_ELEMENTS_PER_LINE = 5

local PANEL = {
	CurrentColor = Color(255, 255, 255),
	RichTextXBackgroundColor = Color(0, 0, 0, 0), -- stupid name or it overrides other stuff (?)
}

function PANEL:Init()
	self:SetAllowLua(false)
	self:SetHTML([[<html>
		<body>
			<style>
				@import url('https://fonts.googleapis.com/css2?family=Roboto:wght@400&display=swap');

				html, body, span {
					padding: 0;
					margin: 0;
					text-shadow: ]] .. (EasyChat.UseDermaSkin and "none;" or [[-1px 1px 2px #000,
						1px 1px 2px #000,
				   		1px -1px 2px #000;
						-1px -1px 2px #000;]])
					.. [[
				}

				::selection {
					background-color: rgba(255, 0, 0, 0.5);
					color: gray;
				}

				::-webkit-scrollbar {
					width: 10px;
					background: var(--scroll-track, rgba(0, 0, 0, 0.25));
				}

				::-webkit-scrollbar-thumb {
					min-height: 24px;
					border: var(--scroll-inset, 1px) solid transparent;
					background: var(--scroll-thumb, rgba(255, 255, 255, 0.22));
					background-clip: padding-box;
				}

				html[data-scrollbar="hover"]::-webkit-scrollbar-thumb:hover,
				html[data-scrollbar="hover"] body::-webkit-scrollbar-thumb:hover {
					background-color: var(--scroll-thumb, rgba(255, 255, 255, 0.35));
				}

				html[data-scrollbar="active"]::-webkit-scrollbar-thumb:active,
				html[data-scrollbar="active"] body::-webkit-scrollbar-thumb:active {
					background-color: var(--scroll-thumb, rgba(255, 255, 255, 0.48));
				}

				::-webkit-scrollbar-corner {
					background: transparent;
				}

				body {
					background: rgba(0, 0, 0, 0);
					color: white;
					font-family: 'Roboto', sans-serif;
					font-size: 16px;
					overflow-x: hidden;
				}

				pre {
					white-space: pre-line;
					overflow-wrap: break-word;
					overflow-wrap: anywhere;
					box-sizing: border-box;
					padding-right: 6px;
					width: 100%;
					height: 95%;
				}

				.blur {
					filter: blur(20px);
				}

				img {

					overflow: hidden;
				}
			</style>
			<pre id="main"></pre>
		</body>
	</html>]])

	self:AddInternalCallback("OnClick", function(signal_value)
		self:ActionSignal("TextClicked", signal_value)
	end)

	self.FindText = nil
	self:AddInternalCallback("GetFindText", function() return self.FindText end)

	local function find_text()
		EasyChat.AskForInput("Найти", function(input)
			self.FindText = input
			self:QueueJavascript("RichTextX.GetFindText(window.find);")
		end, false)
	end
	self:AddInternalCallback("Find", find_text)

	self:AddInternalCallback("OnRightClick", function(selected_text)
		local copy_menu = DermaMenu()
		copy_menu:AddOption("Скопировать", function() SetClipboardText(selected_text) end)
		copy_menu:AddOption("Найти", find_text)
		copy_menu:AddSpacer()
		-- setting the textContent node of the richtext clears all the children and replaces it
		-- with a single text node, it also doesnt invoke chromium HTML parser which is relatively fast
		copy_menu:AddOption("Очистить чат", function() self:QueueJavascript([[RICHTEXT.textContent = "";]]) end)
		copy_menu:AddSpacer()
		copy_menu:AddOption("Отмена", function() copy_menu:Remove() end)
		copy_menu:Open()
	end)

	self:AddInternalCallback("OnTextHover", function(text_value, is_hover)
		self:OnTextHover(text_value, is_hover)
	end)

	self.TextToAppend = {}
	self:AddInternalCallback("GetTextToAppend", function()
		local limit = GetConVar("easychat_modern_text_history_limit"):GetInt() * AVERAGE_AMOUNT_OF_ELEMENTS_PER_LINE

		local data = self.TextToAppend[1] or ""
		table.remove(self.TextToAppend, 1)

		local text, clickable_text_value, css_color = data[1], data[2], data[3]
		return text, clickable_text_value, css_color, limit
	end)
	self.ImageURLToAppend = {}
	self:AddInternalCallback("GetImageURLToAppend", function()
		local limit = GetConVar("easychat_modern_text_history_limit"):GetInt() * AVERAGE_AMOUNT_OF_ELEMENTS_PER_LINE
		local blur = GetConVar("easychat_blur_images"):GetBool()

		local url = self.ImageURLToAppend[1] or ""
		table.remove(self.ImageURLToAppend, 1)
		return url, limit, blur
	end)

	self:AddInternalCallback("Debug", print)

	self:QueueJavascript([[
		const BODY = document.getElementsByTagName("body")[0];
		const RICHTEXT = document.getElementById("main");

		window.addEventListener("contextmenu", (ev) => {
			ev.preventDefault();

			if (ev.target.nodeName == "IMG") {
				RichTextX.OnRightClick(ev.target.src);
				return;
			}

			if (ev.target.nodeName == "SPAN" && ev.target.clickableText) {
				RichTextX.OnRightClick(ev.target.textContent);
				return;
			}

			const selection = window.getSelection();
			RichTextX.OnRightClick(selection.toString());
		});

		window.addEventListener("keydown", (ev) => {
			if (ev.which === 70 && ev.ctrlKey) {
				RichTextX.Find();
				ev.preventDefault();
				return false;
			}
		});

		function atBottom() {
			if (BODY.scrollTop === 0) return true;

			return BODY.scrollTop + window.innerHeight >= BODY.scrollHeight;
		}
	]])

	local last_color = self:GetFGColor()
	local old_insert_color_change = self.InsertColorChange
	self.InsertColorChange = function(_, r, g, b, a)
		last_color = istable(r) and Color(r.r, r.g, r.b) or Color(r, g, b)
		old_insert_color_change(self, last_color.r, last_color.g, last_color.b, last_color.a)
	end

	self.GetLastColorChange = function(_) return last_color end
end

local function to_srgb(value)
	if value <= 0.0031308 then return 12.92 * value end
	return 1.055 * value ^ (1 / 2.4) - 0.055
end

local function scrollbar_color(col, bg, alpha)
	if alpha == 0 then
		return "transparent"
	end

	local opacity = alpha / 255
	local coverage = bg.a / 255
	local css_alpha = 1

	if coverage < 1 then
		local brightness = math.max(col.r, col.g, col.b) / 255
		css_alpha = Lerp(brightness, 1 - (1 - opacity) ^ (1 / 2.2), opacity ^ (1 / 2.2))
	end

	local function channel(fg, base)
		local background = (base / 255) ^ 2.2 * coverage
		local mixed = (fg / 255) ^ 2.2 * opacity + background * (1 - opacity)
		local value = (to_srgb(mixed) - to_srgb(background) * (1 - css_alpha)) / css_alpha
		return math.Clamp(math.floor(value * 255 + 0.5), 0, 255)
	end

	return string.format("rgba(%d,%d,%d,%f)", channel(col.r, bg.r), channel(col.g, bg.g), channel(col.b, bg.b), css_alpha)
end

function PANEL:Think()
	vgui.GetControlTable("DHTML").Think(self)

	if not self:IsLoading() and not EasyChat.UseDermaSkin and EasyChat.GUI.RichText == self then
		local col, bg = EasyChat.OutlayColor, EasyChat.TabColor

		if col == self.ScrollbarColor and bg == self.ScrollbarBackground then
			return
		end

		self:RunJavascript(string.format([[
			(() => {
				const style = document.documentElement.style;
				style.setProperty("--scroll-track", "linear-gradient(to right, %s 1px, transparent 1px)");
				style.setProperty("--scroll-inset", "0px");
				style.setProperty("--scroll-thumb", "%s");
			})();
		]], scrollbar_color(col, bg, col.a), scrollbar_color(col, bg, 150)))

		self.ScrollbarColor = col
		self.ScrollbarBackground = bg
	end
end

function PANEL:AddInternalCallback(name, callback)
	self:AddFunction("RichTextX", name, callback)
end

function PANEL:SetFGColor(r, g, b)
	local color = istable(r) and r or Color(r, g, b)
	self.CurrentColor = color
end

function PANEL:GetFGColor()
	return self.CurrentColor
end

function PANEL:SetBGColor(r, g, b)
	local color = istable(r) and r or Color(r, g, b)
	local css_color = string.format("rgb(%d,%d,%d)", color.r, color.g, color.b)
	self:QueueJavascript(string.format("RICHTEXT.style.background = `%s`;", css_color))
	self.RichTextXBackgroundColor = color
end

function PANEL:GetBGColor()
	return self.RichTextXBackgroundColor
end

-- this sadly relies on surface.GetLuaFonts
function PANEL:SetFontInternal(lua_font)
	if not surface.GetLuaFonts then return end
	local fonts_data, _ = surface.GetLuaFonts()
	local font_data = fonts_data[string.lower(lua_font)]
	if not font_data then return end

	self:SetFontData(font_data)
end

-- compat placeholder
function PANEL:SetUnderlineFont(lua_font)
end

-- for overrides
function PANEL:ActionSignal(signal_name, signal_value)
end

-- for overrides
function PANEL:OnTextHover(text_value, is_hover)
end

function PANEL:AppendText(text)
	local css_color = string.format("rgb(%d,%d,%d)", self.CurrentColor.r, self.CurrentColor.g, self.CurrentColor.b)
	self.TextToAppend[#self.TextToAppend + 1] = { text, self.ClickableTextValue, css_color }

	self:QueueJavascript([[
		RichTextX.GetTextToAppend((text, clickableTextValue, cssColor, limit) => {
			const span = document.createElement("span");
			if (clickableTextValue) {
				span.onclick = () => RichTextX.OnClick(clickableTextValue);
				span.onmouseenter = () => RichTextX.OnTextHover(clickableTextValue, true);
				span.onmouseleave = () => RichTextX.OnTextHover(clickableTextValue, false);
				span.clickableText = true;
				span.style.cursor = "pointer";
			}
			span.style.color = cssColor;
			span.textContent = text;
			isAtBottom = atBottom();
			RICHTEXT.appendChild(span);

			if (limit > 0 && limit <= RICHTEXT.childElementCount && RICHTEXT.children[0]) {
				RICHTEXT.children[0].remove();
			}

			if (isAtBottom) {
				window.scrollTo(0, BODY.scrollHeight);
			}
		});
	]])
end

function PANEL:AppendImageURL(url)
	self.ImageURLToAppend[#self.ImageURLToAppend + 1] = url

	self:QueueJavascript([[
		RichTextX.GetImageURLToAppend((url, limit, blur) => {
			const imgContainer = document.createElement("div");
			imgContainer.style.overflow = "hidden";
			imgContainer.style.display = "inline-block";

			const img = document.createElement("img");
			img.onclick = () => RichTextX.OnClick(url);
			img.style.cursor = "pointer";
			img.src = url;
			img.style.maxWidth = `80%`;
			img.style.maxHeight = `300px`;
			if (blur) {
				img.classList.add('blur');
				img.onmouseover = () => img.classList.remove('blur');
				img.onmouseout = () => img.classList.add('blur');
			}

			isAtBottom = atBottom();
			RICHTEXT.appendChild(document.createElement("br"));
			imgContainer.appendChild(img);
			RICHTEXT.appendChild(imgContainer);
			RICHTEXT.appendChild(document.createElement("br"));

			if (limit > 0 && limit <= RICHTEXT.childElementCount && RICHTEXT.children[0]) {
				RICHTEXT.children[0].remove();
			}

			if (isAtBottom) {
				window.scrollTo(0, BODY.scrollHeight);
			}
		});
	]])
end

function PANEL:InsertColorChange(r, g, b)
	local color = istable(r) and r or Color(r, g, b)
	self.CurrentColor = color
end

function PANEL:InsertClickableTextStart(signal_value)
	self.ClickableTextValue = signal_value
end

function PANEL:InsertClickableTextEnd()
	self.ClickableTextValue = nil
end

function PANEL:GotoTextEnd()
	self:QueueJavascript([[window.scrollTo(0, BODY.scrollHeight);]])
end

function PANEL:GotoTextStart()
	self:QueueJavascript([[window.scrollTo(0, 0);]])
end

function PANEL:SetFontData(font_data)
	local font_size = (font_data.size or 16) - 3
	self:QueueJavascript([[
		RICHTEXT.style.fontFamily = `]] .. (font_data.font or "Roboto") .. [[, sans-serif`;
		RICHTEXT.style.fontSize = `]] .. font_size .. [[px`;
		RICHTEXT.style.fontWeight = `]] .. (font_data.weight or 500) .. [[`;
	]])
end

vgui.Register("RichTextX", PANEL, "DHTML")
