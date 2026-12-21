#pragma once
#include <filesystem>

NS_BEGIN(Editor)

class AuthoringBackup final
{
public:
	static Bool Capture(const std::filesystem::path& target);

	static constexpr size_t KeepPerStem = 10;

private:
	static std::filesystem::path Backup_Directory();
	static std::wstring Timestamp();
	static void Prune(const std::filesystem::path& directory, const std::wstring& stem);
};

NS_END
