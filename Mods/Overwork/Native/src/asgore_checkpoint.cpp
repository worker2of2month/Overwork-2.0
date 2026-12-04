#include "asgore_checkpoint.hpp"
#include "profile.hpp"
#include "items.hpp"
#include <cmath>
#include <fstream>
#include <iomanip>
#include <limits>
#include <sstream>

namespace {
auto checkpointPath() { return profileDirectory()/"asgore-phase-1-5.sav"; }
constexpr char signature[]="UTPR-Asgore-1";
constexpr char openingSignature[]="UTPR-Asgore-Opening-1";
constexpr char phaseTwoSignature[]="UTPR-Asgore-2";
constexpr char phaseTwoMidpointSignature[]="UTPR-Asgore-2.5";
constexpr char counterSignature[]="UTPR-Asgore-Counter-1";
}

std::optional<AsgoreCheckpoint> readAsgoreCheckpoint() {
    const auto path=checkpointPath();
    std::error_code ec;
    if(std::filesystem::file_size(path,ec)>65536 || ec) return {};
    std::ifstream in(path,std::ios::binary);
    AsgoreCheckpoint save;
    auto& p=save.player;
    int count;
    std::string version;
    if(!(in>>version) || (version!=signature && version!=openingSignature && version!=counterSignature &&
                         version!=phaseTwoSignature && version!=phaseTwoMidpointSignature) ||
       !(in>>p.level>>p.hp>>p.maxhp>>save.attack>>p.defense>>p.exp>>p.gold>>save.speed
           >>save.attempt>>save.hate>>save.burning>>save.burnElapsed
           >>std::quoted(p.name)>>std::quoted(p.weapon)>>std::quoted(p.armor)>>count)) return {};
    if(p.level<1 || p.level>99 || !std::isfinite(p.hp) || p.hp<=0 || p.hp>999 ||
       !std::isfinite(p.maxhp) || p.maxhp<1 || p.maxhp>999 || std::floor(p.maxhp)!=p.maxhp ||
       !std::isfinite(save.speed) || save.attempt<1 || save.burning<0 || save.burning>1 ||
       !std::isfinite(save.burnElapsed) || save.burnElapsed<0 || count<0 || count>8) return {};
    const bool midpoint=version==phaseTwoMidpointSignature;
    save.phaseTwo=midpoint || version==phaseTwoSignature;
    if(auto gear=utpr::asgoreStartingGear(p.weapon)) p.weapon=gear->name;
    if(auto gear=utpr::asgoreStartingGear(p.armor)) p.armor=gear->name;
    save.opening=version==openingSignature;
    save.counterTurn=version==counterSignature;
    for(int i=0;i<count;++i) {
        std::string item;
        if(!(in>>std::quoted(item)) || item.empty()) return {};
        utpr::migrateSavedItemName(item);
        p.items.push_back(item);
    }
    std::string field;
    in>>std::ws;
    if(in.peek()=='d') {
        int level;
        if(!(in>>field>>level) || field!="difficulty" || level<1 || level>3) return {};
        save.difficulty=static_cast<CampaignDifficulty>(level);
        in>>std::ws;
    }
    if(!in.eof() && in.peek()=='b') {
        if(!(in>>field>>count) || field!="box" || count<0 || count>10) return {};
        auto& box=p.box.emplace();
        for(int i=0;i<count;++i) {
            std::string name;
            if(!(in>>std::quoted(name))) return {};
            utpr::migrateSavedItemName(name);
            if(!utpr::item(name.c_str())) return {};
            box.push_back(name);
        }
        in>>std::ws;
    }
    if(midpoint || !in.eof()) {
        if(!(in>>field>>save.charge) || field!="charge" || save.charge<0 || save.opening) return {};
        in>>std::ws;
        if(midpoint || !in.eof()) {
            if(!(in>>field>>save.armorPhases>>save.counter>>save.endure>>save.tauntPending) ||
               field!="effects" || save.armorPhases<0) return {};
            in>>std::ws;
            if(midpoint || !in.eof()) {
                if(!(in>>save.healCooldown) || save.healCooldown<0 || save.healCooldown>5) return {};
            }
        }
    }
    if(midpoint) {
        auto& progress=save.progress.emplace();
        if(!(in>>field>>progress.hits>>progress.round>>progress.mendCooldown>>progress.pendingBurn
               >>progress.burnTicks>>progress.nextBurnTickIn) || field!="progress" ||
           progress.hits<AsgorePhaseTwoProgress::firstSavedHit || progress.hits>AsgorePhaseTwoProgress::lastSavedHit ||
           progress.round<1 || progress.mendCooldown<0 || progress.mendCooldown>3 || progress.pendingBurn<0 ||
           progress.burnTicks<0 || !std::isfinite(progress.nextBurnTickIn) || progress.nextBurnTickIn<0) return {};
    }
    in>>std::ws;
    if(!in.eof()) return {};
    return save;
}

AsgoreContinuation asgoreContinuation(const std::optional<AsgoreCheckpoint>& checkpoint) {
    auto epilogue=savedWorldTime(asgoreEpilogueSaveKey);
    if(!checkpoint) return epilogue?AsgoreContinuation::epilogue:AsgoreContinuation::none;
    std::error_code ec;
    if(epilogue && *epilogue>=std::filesystem::last_write_time(checkpointPath(),ec) && !ec)
        return AsgoreContinuation::epilogue;
    return AsgoreContinuation::battle;
}

void writeAsgoreCheckpoint(const AsgoreCheckpoint& save) {
    if(save.difficulty==CampaignDifficulty::nightmare) return;
    const auto& p=save.player;
    std::ostringstream out;
    const char* version=signature;
    if(save.progress) version=phaseTwoMidpointSignature;
    else if(save.phaseTwo) version=phaseTwoSignature;
    else if(save.opening) version=openingSignature;
    else if(save.counterTurn) version=counterSignature;
    out<<std::setprecision(std::numeric_limits<double>::max_digits10)
       <<version<<'\n'<<p.level<<' '<<p.hp<<' '<<p.maxhp<<' '<<save.attack<<' '<<p.defense
       <<' '<<p.exp<<' '<<p.gold<<' '<<save.speed<<'\n'
       <<save.attempt<<' '<<save.hate<<' '<<save.burning<<' '<<save.burnElapsed<<'\n'
       <<std::quoted(p.name)<<' '<<std::quoted(p.weapon)<<' '<<std::quoted(p.armor)<<'\n'
       <<p.items.size()<<'\n';
    for(const auto& item:p.items) out<<std::quoted(item)<<'\n';
    if(save.difficulty!=CampaignDifficulty::hard)
        out<<"difficulty "<<static_cast<int>(save.difficulty)<<'\n';
    if(p.box) {
        out<<"box "<<p.box->size();
        for(const auto& item:*p.box) out<<' '<<std::quoted(item);
        out<<'\n';
    }
    if(!save.opening) {
        const bool active=save.progress || save.armorPhases>0 || save.counter || save.endure || save.tauntPending || save.healCooldown>0;
        if(save.charge>0 || active) out<<"charge "<<save.charge<<'\n';
        if(active) {
            out<<"effects "<<save.armorPhases<<' '<<save.counter<<' '<<save.endure<<' '<<save.tauntPending;
            if(save.progress || save.healCooldown>0) out<<' '<<save.healCooldown;
            out<<'\n';
        }
        if(save.progress) {
            const auto& progress=*save.progress;
            out<<"progress "<<progress.hits<<' '<<progress.round<<' '<<progress.mendCooldown<<' '
               <<progress.pendingBurn<<' '<<progress.burnTicks<<' '<<progress.nextBurnTickIn<<'\n';
        }
    }
    writeProfileFile(checkpointPath(),out.str());
}
